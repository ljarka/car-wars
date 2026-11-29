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
│ • Haptics waveforms (VibrationEffect)   │
│ • Runtime Permissions (API 26+)         │
└─────────────────────────────────────────┘
```

## Technology choices

| Area | Choice | Why | Tradeoffs considered |
|---|---|---|---|
| 3D Game Engine | **Godot 4 — one pinned stable version** (≥ 4.5, exact version in `.godot-version`, ADR 0013; `mobile` renderer for Android Vulkan/GLES3; plain-text `.tscn` / `.tres`) | Full 3D engine (physics, `SpringArm3D`, `GPUParticles3D`, `.glb` import, 3D audio, UI, localization) with **100% text-based files** and first-class `--headless` CLI execution for AI agents (ADR 0001) | Requires installing Godot 4 + export templates via Homebrew/CLI (automated/checked in T-001) |
| Gameplay Language | **Statically typed GDScript 2.0** (`untyped_declaration = error` in `project.godot`) | Native to Godot 4, zero C#/JNI compilation lag, super readable for Claude Code & Antigravity, and strict type hints turn `godot --headless` into a fast static type checker (ADR 0001, ADR 0006) | Slightly slower raw math loops than C#, completely negligible for 2 cars + projectiles at 60 Hz |
| Vehicle Physics | **`RigidBody3D` + 4 Suspension RayCasts** (`game/sim/`, **Jolt Physics** at fixed `60 Hz`, ADR 0013) | Gives bouncy *Vigilante 8* body roll, heavy ramming momentum, and smooth ramp jumps while staying responsive like *Mario Kart* and auto-righting after explosions (ADR 0002) | Custom ~250-line GDScript raycast suspension instead of `VehicleBody3D` (which easily spin-locks or flips upside-down in arcade combat) |
| 3D Models & Audio | **CC0 Public Domain Kits (Kenney)**: `.glb` Car Kit + Arena/Industrial kits + Kenney `.ogg` SFX & CC0 music + `GPUParticles3D` | Cohesive stylized low-poly look, native `.glb` import in Godot without Blender, zero copyright issues, tiny APK; weapons attach visibly to `Marker3D` mounts on roof/hood (ADR 0003) | Stylized arcade aesthetic rather than photorealism — ideal for mobile readability and 60 FPS |
| Local Wireless 2P (Android) | **Kotlin Godot v2 Android Plugin** (`android-plugin/`) wrapping **Google Play Services Nearby Connections** (`Strategy.P2P_POINT_TO_POINT`) | Connects two phones in the same room in 1 tap over BLE/Bluetooth with opportunistic Wi-Fi Direct upgrade (`15–40 ms` RTT upgraded, `40–120 ms` if it stays on Bluetooth — measured in T-009) with **zero Wi-Fi router and zero hotspot** required (ADR 0004, ADR 0012) | Small Kotlin/Gradle subproject producing an `.aar` into `game/addons/carwars_nearby/`; v2 plugins require Godot's **Android Gradle build** export (ADR 0013); requires Google Play Services on the phone |
| Local LAN / Test 2P | **`LanMatchTransport`** (`UDPServer`/`PacketPeerUDP` discovery + `ENetMultiplayerPeer`) & **`LoopbackMatchTransport`** | Lets AI agents and developers run & test full 2-player multiplayer between two Godot processes on Mac, on Android emulators, or headlessly in CI without physical phones (ADR 0004) | Maintaining 2 concrete transports behind `MatchTransport` (~150 lines each) — huge payoff in testability |
| Netcode Model | **Host-Authoritative (`60 Hz` physics on Host)** + **Guest-side prediction of its own car** (ADR 0012); Guest sends `60 Hz` 12-byte `InputPacket` (one-shots as counters), Host sends `30 Hz` `StateSnapshot` + reliable JSON events; opponent interpolated with a `100 ms` buffer | Host authority avoids cross-device physics drift (RigidBody3D, barrels); prediction makes Guest steering feel local even at `40–120 ms` RTT | Small visible corrections after rams on Guest; weapons not predicted in MVP |
| Tilt & Gestures | **`Input.get_gravity()`-based landscape tilt** (fused gravity sensor, low-pass + optional gyro blend, no plugin needed) + **touch zones** (left = throttle swipes, right = fire, golden Special button) + tilt-off steer pads (ADR 0005, ADR 0011) | One steering code path on Android, desktop & emulator; no gesture/fire ambiguity; calibration at every `3-2-1` | `TYPE_GAME_ROTATION_VECTOR` via plugin only if playtests prove gravity too noisy (new ADR) |
| Localization | **Godot CSV Translations** (`game/translations/strings.csv`, `en` + `pl`) | Built into Godot (`tr("KEY")`); automatically picks Polish or English from phone OS locale with manual override in Settings | All UI strings must go through `strings.csv` keys (checked by `check-boundaries.sh`) |
| Automated Testing | **Headless GDScript Test Runner** (`godot --headless --path game -s res://tests/run_tests.gd`) + **JUnit 5** in `android-plugin/` | Zero external addon breakage; runs pure unit tests, headless physics/arena scenes, AI bot matches, and 2P loopback matches from CLI; quick suite `< 15 s`, long bot/2P simulations run faster than real time via `--fixed-fps` (ADR 0006, ADR 0013) | `--headless` has no renderer: visual checks use windowed screenshot runs on macOS (ADR 0013) |
| Quality Gate | `./scripts/verify.sh` = `check-boundaries.sh` + headless GDScript import/type-check + `run_tests.gd` + `android-plugin` Gradle check + debug APK export | Single source of truth for Antigravity, Claude Code, and GitHub Actions CI (ADR 0006, ADR 0008) | `--quick` skips Gradle/APK export when iterating purely on GDScript |
| Live Tuning | **`TuningConfig` (`default_tuning.json` + `user://tuning_overrides.json`)** + schema-driven **`TUNE` Panel (`COPY DIFF JSON`)** | Owner tunes the "last 20%" of game feel live on the phone and pastes a minimal JSON diff to AI agents (ADR 0009) | All gameplay constants must go through `TuningConfig` rather than hardcoded script literals |
| Releases & Phone Updates | **GitHub Actions (`release.yml` on `v*` tags) → GitHub Releases → Obtainium** | Exact *Picfort* workflow: signed `car-wars-vX.Y.Z.apk` with monotonic `version_code`, 1-tap phone updates preserving local stats & tuning overrides (ADR 0010) | Requires 4 `CARWARS_KEYSTORE_*` secrets configured once on GitHub |

## Constraints

- **Target platform:** Android (`minSdk 26`; `targetSdk`/`compileSdk` = default of the pinned Godot Gradle build template, recorded in T-002; `arm64-v8a` + `x86_64` for emulator), landscape orientation (`sensor_landscape`).
- **Pinned engine:** Godot `<recorded in T-001>` (`.godot-version`) · **Target test devices:** `<owner's phones, recorded in T-002>`.
- **Performance budget:** Locked **60 FPS** on the target devices (≈ ≤ 150 draw calls, ≤ 16 active projectiles, quality auto-downgrade per game-design §10; `mobile` renderer, low-poly `.glb` meshes, pooled projectiles/particles, compact binary `StreamPeerBuffer` packets with zero per-frame JSON allocations).
- **Language convention:** Code, comments, file names, commit messages, and docs in **English**; in-game player-facing text in **English (`en`) and Polish (`pl`)**.
- **No secrets in git:** Android release keystores, `export_credentials.cfg`, `.env`, and AI tool state stay gitignored.
