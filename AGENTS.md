# Car Wars — AGENTS.md

Android 3D vehicular combat game (*Vigilante 8* × *Mario Kart Battle* × *Burnout* slow-mo), built
with **Godot 4** (strictly typed GDScript + plain-text `.tscn`/`.tres` + CC0 `.glb` kits) and a
lightweight **Kotlin Android plugin** for Google Nearby Connections 1-tap wireless 2-player duels.

This file is the index. Keep it short (< 140 lines); details live where the table below says.

## Start here (every session — protect your context window!)

1. Read this file, then check [docs/tasks/README.md](docs/tasks/README.md) and take the single
   `ready` task (unless the owner gave a specific request).
2. **Do NOT scan the whole repo.** Read **ONLY** the files listed in the task's `Read first (context budget)`
   header plus the `<dir>/AGENTS.md` of the 1–2 folders you touch ([ADR 0008](docs/decisions/0008-context-hygiene-and-plugin-registries.md)).
3. Once bootstrapped (T-001), run `./scripts/verify.sh --quick` (or full `./scripts/verify.sh`)
   before and after your changes; it must stay green.
4. Finish with the Definition of Done below; leave the next task `ready`.

## Where knowledge lives

| Need | Read |
|---|---|
| **Constitution (why, how, what next)** | [specs/mission.md](specs/mission.md), [specs/tech-stack.md](specs/tech-stack.md), [specs/roadmap.md](specs/roadmap.md) |
| **Game mechanics, vehicles, weapons, slow-mo, arenas** | [specs/game-design.md](specs/game-design.md) |
| **Local wireless 2P multiplayer protocol** | [specs/networking.md](specs/networking.md) |
| **Live Game-Feel `TUNE` Panel & `COPY DIFF JSON`** | [docs/tuning-panel.md](docs/tuning-panel.md) |
| **In-game AI Debug Overlay (`COPY FOR AI`) & canonical IDs** | [docs/debug-protocol.md](docs/debug-protocol.md) |
| **GitHub Actions Releases & Obtainium setup** | [docs/release-and-obtainium.md](docs/release-and-obtainium.md) |
| **What to do next, exactly** | [docs/tasks/README.md](docs/tasks/README.md) (`T-001`–`T-024`) |
| **Architecture Decision Records (ADRs)** | [docs/decisions/README.md](docs/decisions/README.md) (`0001`–`0013`) |
| **Current status** | [docs/STATUS.md](docs/STATUS.md) |
| **Subsystem scope & file list (`< 60` lines each)** | `game/<dir>/AGENTS.md`, `android-plugin/AGENTS.md` |

## Repository & subsystem map

| Path | Scope | Status |
|---|---|---|
| `game/config/` | `default_tuning.json` + `tuning_schema.gd` (single source of truth for all game-feel numbers) | planned (T-004/T-007) |
| `game/core/` | Pure `RefCounted` models, `TuningConfig`, gesture/gyro/aim math, `FlightRecorder`, clocks, net codec, profile | planned (T-004–T-021) |
| `game/sim/` | `RigidBody3D` + 4-raycast `chassis_physics.gd`, `WeaponRegistry`, Specials, *Burnout* `SlowMoDirector`, props, AI bot, `HapticsDirector` | planned (T-004–T-017) |
| `game/vehicles/` | `VehicleRegistry` + 4 isolated cars (**Crusher** Garbage Truck, **Interceptor**, **Bruiser**, **Viper**) | planned (T-013–T-014) |
| `game/arenas/` | `arena_builder.gd` + `layout.json`, `ArenaRegistry`, sandbox + 3 arenas (*Desert Canyon*, *Scrapyard Ring*, *Rooftop Helipad*) | planned (T-007, T-015–T-016) |
| `game/input/` | Gravity-based landscape tilt, touch zones (left swipes / right fire), tilt-off pads, keyboard fallback | planned (T-005) |
| `game/net/` | `MatchTransport` (`NearbyMatchTransport`, `LanMatchTransport` ENet/UDP, `LoopbackMatchTransport`) + Host-Auth sync with Guest prediction | planned (T-008–T-009, T-021–T-023) |
| `game/ui/` | Menus, 3D Garage, 2P Lobby, Battle HUD, **`TUNE` Panel**, **`DBG` Overlay**, EN+PL CSV | planned (T-006–T-022) |
| `game/assets/` | CC0 `.glb` models (Kenney Car/Arena kits), CC0 `.ogg` SFX & music, shaders, `GPUParticles3D` presets | planned (T-002/T-010/T-024) |
| `game/tests/` | Headless CLI test runner (`run_tests.gd`) + `capture_readme_screenshots.gd` | planned (T-001/T-020) |
| `android-plugin/` | Kotlin + Gradle Godot v2 Android plugin (`CarWarsNearby`: Nearby Connections `P2P_POINT_TO_POINT` + haptic waveforms) | planned (T-002/T-009/T-023) |

## Architecture & Context-Hygiene Rules

1. **Hard file-size caps (`scripts/check-boundaries.sh`, ADR 0008):**
   - `.gd` / `.kt` ≤ **300 lines**; `.tscn` / `.tres` ≤ **250 lines** (zero inline binary/vertex array blobs!).
   - Root `AGENTS.md` `< 140` lines; subsystem `AGENTS.md` `< 60` lines.
2. **Zero magic gameplay numbers (ADR 0009).** Physics, gyro, camera, slow-mo, vehicle, and weapon
   constants live in `game/config/default_tuning.json` (`TuningConfig`) so the owner can tune them
   live on the phone (`TUNE` → `COPY DIFF JSON`). Specs give initial values; the JSON wins.
   Every timer declares its clock: `SimClock` (scaled by slow-mo) or `RealClock` (ADR 0012).
3. **Plug-in registries (`VehicleRegistry`, `WeaponRegistry`, `ArenaRegistry`).** Adding/editing one
   car, weapon, Special, or arena never touches the others (ADR 0008).
4. **100% text-driven & strictly typed.** `untyped_declaration = error` in `project.godot` (ADR 0001, ADR 0006).
5. **Dual-mode transport & synced tuning.** Multiplayer talks only to `MatchTransport`; Host sends
   its active `tuning_diff` in `match_start` (ADR 0004, ADR 0009).
6. **AI Telemetry & Screenshots.** Log events with canonical IDs to `FlightRecorder` (`COPY FOR AI`)
   and refresh `docs/screenshots/*.png` via `./scripts/capture-screenshots.sh` when visuals change (ADR 0007).
7. **Git & Obtainium Releases (ADR 0010).** Commit messages use `feat: T-XXX ...` / `fix: T-XXX ...`
   / `docs: ...` (feeds `release.yml` notes for Obtainium). Push or tag only when the owner asks.

## Definition of Done (every task)

- [ ] `./scripts/verify.sh` green (file-size & boundary checks, static typing, headless tests, Kotlin plugin, APK).
- [ ] Visual/UI changes verified via screenshots; `README.md` PNGs refreshed & inspected if affected.
- [ ] Subsystem `AGENTS.md` (`< 60` lines) updated for every folder touched.
- [ ] New decision → ADR; task marked `done (<hash>)` in `docs/tasks/README.md` and `docs/STATUS.md`.

## Environment & Key Commands

- **Godot 4, exact version pinned in `.godot-version`** (Jolt physics, Android Gradle build template; ADR 0013) + **JDK 21** + **Android SDK** (`minSdk 26`; target/compile SDK = template default).
- `./scripts/verify.sh` · `./scripts/verify.sh --quick` · `./scripts/capture-screenshots.sh` · `./scripts/pull-bug-report.sh`.
