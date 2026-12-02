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
│ • Multicast lock, external files dir    │
│ • Runtime Permissions (API 26+)         │
└─────────────────────────────────────────┘
```

## Technology choices

| Area | Choice | Why | Tradeoffs considered |
|---|---|---|---|
| 3D Game Engine | **Godot 4 — one pinned stable patch version: `4.6.3-stable`** (≥ 4.5, exact version in `.godot-version`, ADR 0013; `mobile` renderer for Android Vulkan/GLES3; plain-text `.tscn` / `.tres`) | Full 3D engine (physics, `SpringArm3D`, `GPUParticles3D`, `.glb` import, 3D audio, UI, localization) with **100% text-based files** and first-class `--headless` CLI execution for AI agents (ADR 0001) | Requires installing the pinned Godot + matching export templates (checked by `verify.sh`); `.uid`/`.import` sidecar files are committed (ADR 0001) |
| Gameplay Language | **Statically typed GDScript 2.0** (`untyped_declaration = error` in `project.godot`) | Native to Godot 4, zero C#/JNI compilation lag, super readable for Claude Code & Antigravity, and strict type hints turn `godot --headless` into a fast static type checker (ADR 0001, ADR 0006) | Slightly slower raw math loops than C#, completely negligible for 2 cars + projectiles at 60 Hz |
| Vehicle Physics | **`RigidBody3D` + 4 Suspension RayCasts** (`game/sim/`, **Jolt Physics** at fixed `60 Hz`, physics interpolation on, ADR 0002, ADR 0013) | Gives bouncy *Vigilante 8* body roll, heavy ramming momentum, and smooth ramp jumps while staying responsive like *Mario Kart* and auto-righting after explosions (ADR 0002) | Custom GDScript suspension split into `suspension` / `drive_model` / `ram_detector` / `auto_righting` (each ≤ 300 lines) instead of `VehicleBody3D`; strict time-scale rules (no per-tick impulses) |
| 3D Models & Audio | **CC0 Public Domain Kits (Kenney)**: `.glb` Car Kit + Arena/Industrial kits + Kenney `.ogg` SFX & CC0 music + `GPUParticles3D` | Cohesive stylized low-poly look, native `.glb` import in Godot without Blender, zero copyright issues, tiny APK; weapons attach visibly to `Marker3D` mounts on roof/hood (ADR 0003) | Stylized arcade aesthetic rather than photorealism — ideal for mobile readability and 60 FPS; one shared look (environment, palettes, `world_surface` shader, UI theme) and script-generated assets (`tools/assets/` → `./scripts/build-assets.sh`, scripted Blender allowed locally, outputs committed) per ADR 0016 |
| Local Wireless 2P (Android) | **Kotlin Godot v2 Android Plugin** (`android-plugin/`) wrapping **Google Play Services Nearby Connections** (`Strategy.P2P_POINT_TO_POINT`) | Connects two phones in the same room in 1 tap over BLE/Bluetooth with opportunistic Wi-Fi Direct upgrade (`15–40 ms` RTT upgraded, `40–120 ms` if it stays on Bluetooth — measured in T-009) with **zero Wi-Fi router and zero hotspot** required (ADR 0004, ADR 0012) | Small Kotlin/Gradle subproject producing an `.aar` into `game/addons/carwars_nearby/`; v2 plugins (`plugin.cfg` + `EditorExportPlugin`, not `.gdap`) require Godot's **Android Gradle build** export (ADR 0013, ADR 0014); AGP/Kotlin versions aligned with the template; send-side backpressure; requires Google Play Services on the phone |
| Local LAN / Test 2P | **`LanMatchTransport`** (`UDPServer`/`PacketPeerUDP` discovery + `ENetMultiplayerPeer`) & **`LoopbackMatchTransport`** | Lets AI agents and developers run & test full 2-player multiplayer between two Godot processes on Mac, desktop ↔ emulator (join by IP `10.0.2.2`; two emulators cannot see each other), phones on one Wi-Fi (multicast lock via plugin), or headlessly in CI (ADR 0004) | Maintaining 2 concrete transports behind `MatchTransport` (~150 lines each) — huge payoff in testability |
| Netcode Model | **Host-Authoritative (`60 Hz` physics on Host)** + **Guest-side prediction of its own car** (ADR 0012); Guest sends batched per-tick `InputPacket`s (≤ 60 B with `match_id_hash`, last 4–12 ticks by send rate, one-shots as counters; `60 Hz` LAN / `30 Hz` Nearby), Host consumes one input per tick from a jitter queue, Host sends `30 Hz` `StateSnapshot` (≤ 419 B) + reliable JSON events; opponent interpolated with a `100 ms` buffer; Host-applied impulses resolved by **authority-follow** (Guest adopts the extrapolated Host state) | Host authority avoids cross-device physics drift (RigidBody3D, barrels); prediction makes Guest steering feel local even at `40–120 ms` RTT | Small visible corrections after rams/knockbacks on Guest; weapons not predicted in MVP; persistent state replicated through `Authority` snapshot writer/reader hooks owned by each feature; every gameplay mutation goes through `Authority` from day one (ADR 0015) |
| Tilt & Gestures | **`Input.get_gravity()`-based landscape tilt** (fused gravity sensor, low-pass + optional gyro blend, no plugin needed) + **touch zones** (left = throttle swipes, right = fire, golden Special button) + tilt-off steer pads (ADR 0005, ADR 0011) | One steering code path on Android, desktop & emulator; no gesture/fire ambiguity; calibration at every `3-2-1` with orientation locked per round; layout inside the display safe area | `TYPE_GAME_ROTATION_VECTOR` via plugin only if playtests prove gravity too noisy (new ADR) |
| Localization | **Godot CSV Translations** (`game/translations/strings.csv`, `en` + `pl`) | Built into Godot (`tr("KEY")`); automatically picks Polish or English from phone OS locale with manual override in Settings | All UI strings must go through `strings.csv` keys (checked by `check-boundaries.sh`) |
| Automated Testing | **Headless scene-based GDScript test runner** (`godot --headless --path game --fixed-fps 60 res://tests/runner/test_runner.tscn`) + **JUnit 5** in `android-plugin/` + **windowed smoke suite** for UI/lifecycle/time-scale regressions | Zero external addon breakage; loads every script **and every scene/resource** first (parse errors and broken hand-written scenes fail), runs `tests/unit` (pure), `tests/sim` (physics, arenas, bot matches, 2P loopback) and `tests/net_real` (real sockets, wall clock); stderr scanned for `SCRIPT ERROR`; `--quick` suite `< 30 s`; long simulations run faster than real time via `--fixed-fps` (ADR 0006, ADR 0013) | `--headless` has no renderer: agents look at their scenes with the windowed `./scripts/capture-scene.sh` (macOS, from T-001) and renderer/lifecycle smoke checks run windowed (ADR 0007, ADR 0013) |
| Quality Gate | `./scripts/verify.sh` = version check + `check-boundaries.sh` + import + all-scripts load + `tests/unit` + `tests/sim` + `android-plugin` Gradle (debug + release AAR) + debug APK export + merged-manifest checks | Single source of truth for Antigravity, Claude Code, and GitHub Actions CI (ADR 0006, ADR 0008, ADR 0014) | `--quick` (boundaries + import + load + `tests/unit`) while iterating; CI and releases always run the full tier |
| Live Tuning | **`TuningConfig` (`default_tuning.json` + `tuning_schema.json` + `user://tuning_overrides.json`)** with `sim`/`local` scopes + schema-driven **`TUNE` Panel (`COPY DIFF JSON`)** | Owner tunes the "last 20%" of game feel live on the phone and pastes a minimal JSON diff to AI agents (ADR 0009) | All gameplay constants must go through `TuningConfig`; only `sim` keys are synced in 2P, guarded by `sim_schema_hash` + `sim_defaults_hash` (ADR 0009) |
| Releases & Phone Updates | **GitHub Actions (`release.yml` on `v*` tags) → GitHub Releases → Obtainium** | Exact *Picfort* workflow: signed `car-wars-vX.Y.Z.apk` with semver-derived monotonic `version_code`, 1-tap phone updates preserving local stats & tuning overrides; debug builds use package `io.carwars.game.debug` (ADR 0010) | Requires 3 secrets (`CARWARS_KEYSTORE_BASE64`, `CARWARS_KEY_ALIAS`, `CARWARS_KEYSTORE_PASSWORD`) configured once on GitHub |

## Constraints

- **Target platform:** Android (`minSdk 26`; **`targetSdk 36`, `compileSdk 36`, build-tools `36.1.0`, NDK `29.0.14206865`, AGP `8.6.1`, Gradle `8.11.1`, Kotlin `2.1.21`, JDK `17`** = Godot 4.6.3 template values from `config.gradle`, recorded in T-002; `play-services-nearby 19.3.0` (newest readable by Kotlin 2.1); `arm64-v8a` + `x86_64` for emulator), landscape orientation (`sensor_landscape`, locked per round), `android:appCategory="game"`.
- **Android packages:** `io.carwars.game` (release, Obtainium) · `io.carwars.game.debug` (debug/CI, side by side).
- **Pinned engine:** **`4.6.3-stable`** in `.godot-version` (chosen in T-001: latest patch of the mature 4.6 line; installed by `./scripts/install-godot.sh`; changed only in a dedicated upgrade task + ADR) · **Target test devices:** **Nothing Phone 4a Pro** and **Google Pixel 6** (owner, 2026-12-02; the Pixel 6 is the low end for the 60 FPS budget); emulator check: AVD `Medium_Phone_API_37.0` (arm64, API 37).
- **Performance budget:** Locked **60 FPS** on the target devices (≈ ≤ 150 draw calls, ≤ 16 active projectiles, quality auto-downgrade per game-design §10; `mobile` renderer, low-poly `.glb` meshes, pooled projectiles/particles, compact binary `StreamPeerBuffer` packets with zero per-frame JSON allocations).
- **Language convention:** Code, comments, file names, commit messages, and docs in **English**; in-game player-facing text in **English (`en`) and Polish (`pl`)**.
- **No secrets in git:** Android release keystores, `export_credentials.cfg`, `.env`, and AI tool state stay gitignored.
