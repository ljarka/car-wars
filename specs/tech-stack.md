# Tech stack

> Part of the project constitution: [mission](mission.md) (why) · **tech stack** (how) ·
> [roadmap](roadmap.md) (what and when). Single architectural decisions live in
> [docs/decisions/](../docs/decisions/README.md) (ADRs).

## Architecture shape

```
┌─────────────────────────────────────────────────────────────────────────┐
│                         game/ (Godot 4 Project)                         │
│                                                                         │
│  ┌──────────────────┐   ┌──────────────────┐   ┌─────────────────────┐  │
│  │    game/ui/      │   │   game/arenas/   │   │   game/vehicles/    │  │
│  │ Menus, 2P Lobby, │   │ 3 Interactive 3D │   │ 4 CC0 .glb Cars +   │  │
│  │ Garage, Battle   │   │ Arenas (.tscn) + │   │ Roof/Hood Weapon    │  │
│  │ HUD, EN+PL CSV   │   │ Barrels & Rails  │   │ Mounts (.tscn/.tres)│  │
│  └────────┬─────────┘   └────────┬─────────┘   └──────────┬──────────┘  │
│           │                      │                        │             │
│           ▼                      ▼                        ▼             │
│  ┌──────────────────┐   ┌────────────────────────────────────────────┐  │
│  │   game/input/    │   │                 game/sim/                  │  │
│  │ Gyro Steering +  │──►│ RigidBody3D + 4-Raycast Arcade Suspension, │  │
│  │ Swipe/Tap State  │   │ Aim-Assist, Weapons, Specials, Crates,     │  │
│  │ Machine + KB/Sim │   │ Destructible Props, AI Bot, Best-of-3      │  │
│  └──────────────────┘   └──────────────────────┬─────────────────────┘  │
│                                                │                        │
│  ┌─────────────────────────────────────────────▼─────────────────────┐  │
│  │                            game/net/                              │  │
│  │      Host-Authoritative Sync + MatchTransport Abstraction         │  │
│  │  ┌───────────────────┐ ┌──────────────────┐ ┌──────────────────┐  │  │
│  │  │NearbyMatchTransp. │ │LanMatchTransport │ │LoopbackTransport │  │  │
│  │  │(Android Singleton)│ │(ENet + UDP Disc.)│ │(Headless Tests)  │  │  │
│  │  └─────────┬─────────┘ └──────────────────┘ └──────────────────┘  │  │
│  └────────────┼──────────────────────────────────────────────────────┘  │
│               │          ┌───────────────────────────────────────────┐  │
│               │          │                game/core/                 │  │
│               │          │ Pure RefCounted Models, Math, Packet      │  │
│               │          │ Binary/JSON Codecs, Local Stats & Config  │  │
│               │          └───────────────────────────────────────────┘  │
└───────────────┼─────────────────────────────────────────────────────────┘
                ▼
┌─────────────────────────────────────────┐
│     android-plugin/ (Kotlin + Gradle)   │
│ GodotPlugin v2 AAR:                     │
│ • Google Nearby Connections (P2P 1v1)   │
│ • Android TYPE_GAME_ROTATION_VECTOR     │
│ • Runtime Permissions (API 26–37)       │
└─────────────────────────────────────────┘
```

## Technology choices

| Area | Choice | Why | Tradeoffs considered |
|---|---|---|---|
| 3D Game Engine | **Godot 4.3+ / 4.4** (`mobile` renderer for Android Vulkan/GLES3; plain-text `.tscn` / `.tres`) | Full 3D engine (physics, `SpringArm3D`, `GPUParticles3D`, `.glb` import, 3D audio, UI, localization) with **100% text-based files** and first-class `--headless` CLI execution for AI agents (ADR 0001) | Requires installing Godot 4 + export templates via Homebrew/CLI (automated/checked in T-001) |
| Gameplay Language | **Statically typed GDScript 2.0** (`untyped_declaration = error` in `project.godot`) | Native to Godot 4, zero C#/JNI compilation lag, super readable for Claude Code & Antigravity, and strict type hints turn `godot --headless` into a fast static type checker (ADR 0001, ADR 0006) | Slightly slower raw math loops than C#, completely negligible for 2 cars + projectiles at 60 Hz |
| Vehicle Physics | **`RigidBody3D` + 4 Suspension RayCasts** (`game/sim/`, Jolt / GodotPhysics3D at fixed `60 Hz`) | Gives bouncy *Vigilante 8* body roll, heavy ramming momentum, and smooth ramp jumps while staying responsive like *Mario Kart* and auto-righting after explosions (ADR 0002) | Custom ~250-line GDScript raycast suspension instead of `VehicleBody3D` (which easily spin-locks or flips upside-down in arcade combat) |
| 3D Models & Audio | **CC0 Public Domain Kits (Kenney)**: `.glb` Car Kit + Arena/Industrial kits + Kenney `.ogg` SFX & CC0 music + `GPUParticles3D` | Cohesive stylized low-poly look, native `.glb` import in Godot without Blender, zero copyright issues, tiny APK; weapons attach visibly to `Marker3D` mounts on roof/hood (ADR 0003) | Stylized arcade aesthetic rather than photorealism — ideal for mobile readability and 60 FPS |
| Local Wireless 2P (Android) | **Kotlin Godot v2 Android Plugin** (`android-plugin/`) wrapping **Google Play Services Nearby Connections** (`Strategy.P2P_POINT_TO_POINT`) | Connects two phones in the same room in 1 tap over BLE + Wi-Fi Direct (~10–25 ms RTT) with **zero Wi-Fi router and zero hotspot** required (ADR 0004) | Small ~200-line Kotlin/Gradle subproject producing an `.aar` into `game/addons/carwars_nearby/`; built automatically with JDK 21 + Android SDK |
| Local LAN / Test 2P | **`LanMatchTransport`** (`UDPServer`/`PacketPeerUDP` discovery + `ENetMultiplayerPeer`) & **`LoopbackMatchTransport`** | Lets AI agents and developers run & test full 2-player multiplayer between two Godot processes on Mac, on Android emulators, or headlessly in CI without physical phones (ADR 0004) | Maintaining 2 concrete transports behind `MatchTransport` (~150 lines each) — huge payoff in testability |
| Netcode Model | **Host-Authoritative (`60 Hz` physics on Host)**; Guest sends `30 Hz` compact binary `InputPacket` (`StreamPeerBuffer`) and interpolates `20–30 Hz` `StateSnapshot` + reliable JSON events | Room-scale Wi-Fi Direct / LAN RTT is 10–25 ms; host-authoritative avoids cross-device physics drift (especially with `RigidBody3D` & explosive barrels) | ~15–20 ms input latency on Guest, masked by client snapshot interpolation and immediate local steering visuals |
| Gyro & Gestures | **Landscape `TYPE_GAME_ROTATION_VECTOR`** (via Kotlin plugin on Android, `Input.get_gravity()`/`get_gyroscope()` fallback elsewhere) + pure-GDScript **Gesture State Machine** + Golden Special HUD button | Zero-drift tilt steering with match-start calibration; crisp `R / STOP / DRIVE` + `BOOST` swipes; independent Standard Weapon (right-tap) & Special (HUD button) firing (ADR 0005) | Landscape `ROTATION_90` vs `ROTATION_270` sign handling tested explicitly in unit tests |
| Localization | **Godot CSV Translations** (`game/translations/strings.csv`, `en` + `pl`) | Built into Godot (`tr("KEY")`); automatically picks Polish or English from phone OS locale with manual override in Settings | All UI strings must go through `strings.csv` keys (checked by `check-boundaries.sh`) |
| Automated Testing | **Headless GDScript Test Runner** (`godot --headless --path game -s res://tests/run_tests.gd`) + **JUnit 5** in `android-plugin/` | Zero external addon breakage; runs pure unit tests, headless physics/arena scenes, AI bot matches, and 2P loopback matches in ~2–4 seconds from CLI (ADR 0006) | Visual shader/GPU rendering bugs still require screenshot inspection on desktop/emulator |
| Quality Gate | `./scripts/verify.sh` = `check-boundaries.sh` + headless GDScript import/type-check + `run_tests.gd` + `android-plugin` Gradle check + debug APK export | Single source of truth for Antigravity, Claude Code, and GitHub Actions CI (ADR 0006, ADR 0008) | `--quick` skips Gradle/APK export when iterating purely on GDScript |
| Live Tuning | **`TuningConfig` (`default_tuning.json` + `user://tuning_overrides.json`)** + schema-driven **`TUNE` Panel (`COPY DIFF JSON`)** | Owner tunes the "last 20%" of game feel live on the phone and pastes a minimal JSON diff to AI agents (ADR 0009) | All gameplay constants must go through `TuningConfig` rather than hardcoded script literals |
| Releases & Phone Updates | **GitHub Actions (`release.yml` on `v*` tags) → GitHub Releases → Obtainium** | Exact *Picfort* workflow: signed `car-wars-vX.Y.Z.apk` with monotonic `version_code`, 1-tap phone updates preserving local stats & tuning overrides (ADR 0010) | Requires 4 `CARWARS_KEYSTORE_*` secrets configured once on GitHub |

## Constraints

- **Target platform:** Android (`minSdk 26`, `targetSdk 36`, `compileSdk 37`, `arm64-v8a` + `x86_64` for emulator), landscape orientation (`sensor_landscape`).
- **Performance budget:** Locked **60 FPS** on mid-range Android phones (`mobile` renderer, low-poly `.glb` meshes, pooled projectiles/particles, compact binary `StreamPeerBuffer` packets with zero per-frame JSON allocations).
- **Language convention:** Code, comments, file names, commit messages, and docs in **English**; in-game player-facing text in **English (`en`) and Polish (`pl`)**.
- **No secrets in git:** Android release keystores, `export_credentials.cfg`, `.env`, and AI tool state stay gitignored.
