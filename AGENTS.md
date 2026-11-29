# Car Wars — AGENTS.md

Android 3D vehicular combat game (*Vigilante 8* × *Mario Kart Battle* × *Burnout* slow-mo), built
with **Godot 4** (strictly typed GDScript + plain-text `.tscn`/`.tres` + CC0 `.glb` kits) and a
lightweight **Kotlin Android plugin** for Google Nearby Connections 1-tap wireless 2-player duels.

This file is the index. Keep it short (< 140 lines); details live where the table below says.

## Start here (every session — protect your context window!)

1. Read this file, then check [docs/tasks/README.md](docs/tasks/README.md) and take the single
   `ready` task (unless the owner gave a specific request).
2. **Do NOT scan the whole repo.** Read **ONLY** the files listed in the task's `Read first (context budget)`
   header plus the `<dir>/AGENTS.md` of the folders you touch or depend on — their **Public API**
   section replaces reading other subsystems' source ([ADR 0008](docs/decisions/0008-context-hygiene-and-plugin-registries.md)).
3. Once bootstrapped (T-001), run `./scripts/verify.sh --quick` while iterating and the full
   `./scripts/verify.sh` before marking a task done; it must stay green.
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
| **What to do next, exactly** | [docs/tasks/README.md](docs/tasks/README.md) (`T-001`–`T-025`) |
| **Architecture Decision Records (ADRs)** | [docs/decisions/README.md](docs/decisions/README.md) (`0001`–`0015`) |
| **Current status** | [docs/STATUS.md](docs/STATUS.md) |
| **Subsystem scope, files & Public API (`< 60` lines each)** | `game/<dir>/AGENTS.md`, `android-plugin/AGENTS.md` |

## Repository & subsystem map

| Path | Scope | Status |
|---|---|---|
| `game/config/` | `default_tuning.json` + `tuning_schema.json` (`sim`/`local` scopes) + `Tuning` autoload | planned (T-004/T-007) |
| `game/core/` | Pure `RefCounted`: `TuningConfig`, clocks, gesture/gyro/touch/aim math, `FlightRecorder`, sim event schema, net codec, round rules, profile | planned (T-004–T-022) |
| `game/sim/` | `Authority`, split raycast chassis, weapons, Specials, `SlowMoDirector`, props, match, bot, `HapticsDirector`, audio | planned (T-004–T-025) |
| `game/vehicles/` | `VehicleRegistry` + prototype car + 4 isolated cars (**Crusher**, **Interceptor**, **Bruiser**, **Viper**) | planned (T-007, T-013–T-014) |
| `game/arenas/` | Prefabs, sandbox, `arena_builder.gd` + `layout.json`, `ArenaRegistry`, 3 arenas | planned (T-007, T-015–T-016) |
| `game/input/` | Gravity-based tilt, touch zones (left swipes / right fire), tilt-off pads, keyboard, orientation lock | planned (T-005) |
| `game/net/` | `MatchTransport` (`Nearby`, `LAN`, `Loopback`), host/guest sessions, prediction, interpolation, lobby | planned (T-008–T-009, T-022–T-024) |
| `game/ui/` | `DBG` overlay, **`TUNE` panel**, HUD (`ui/hud/`), Pause, menus, Garage, 2P Lobby | planned (T-006–T-023) |
| `game/platform/` | `AndroidBridge` autoload — the only code touching the `CarWarsNearby` singleton | planned (T-002) |
| `game/assets/` | CC0 `.glb` (Kenney), CC0 `.ogg`, shaders, particle presets + `LICENSE-ASSETS.md` | planned (T-002) |
| `game/tests/` | Scene runner (`tests/runner/`), `tests/unit/`, `tests/sim/`, fixtures, screenshot capture | planned (T-001/T-021) |
| `android-plugin/` | Kotlin v2 plugin `CarWarsNearby`: Nearby `P2P_POINT_TO_POINT` + backpressure, haptics, multicast lock, files dir | planned (T-002/T-009/T-024) |

## Architecture & Context-Hygiene Rules

1. **Hard file-size caps (`scripts/check-boundaries.sh`, ADR 0008):**
   - `.gd` / `.kt` ≤ **300 lines**; `.tscn` / `.tres` default ≤ **250 lines** (ADR 0008 allowlist:
     root composition scenes may be ≤ **400** with blob rules still enforced); no inline array literal
     `> 64` elements, no inline meshes/hulls/textures.
   - Root `AGENTS.md` `< 140` lines; subsystem `AGENTS.md` `< 60` lines with `Scope`, `Files`,
     `Public API`, `Tests`.
2. **Zero magic gameplay numbers (ADR 0009).** All tunables live in `game/config/default_tuning.json`
   (+ schema). Specs give initial values; the JSON wins. Categories are `sim` (synced in 2P) or
   `local` (per device). Every timer declares its clock: `SimClock` or `RealClock` (ADR 0012).
3. **Time-scale safety (ADR 0002).** No per-tick impulses; sim time from scaled `delta`; never
   `Engine.time_scale = 0`; real-time UI uses `ignore_time_scale`.
4. **Authority from day one (ADR 0015).** Every gameplay mutation is guarded by
   `Authority.is_authority` and announced with `Authority.emit(...)`; VFX/SFX/haptics/HUD react only
   to `sim_event`. Feature tasks extend the loopback test.
5. **Plug-in registries (`VehicleRegistry`, `WeaponRegistry`, `ArenaRegistry`).** Adding/editing one
   car, weapon, Special, or arena never touches the others (ADR 0008).
6. **100% text-driven & strictly typed.** `untyped_declaration = error`; generated `.uid`/`.import`
   files are committed (ADR 0001, ADR 0006).
7. **Shared files are append-only** and always allowed: `project.godot` sections, `strings.csv`,
   tuning JSONs, `sim_event_schema.gd`, `net_codec.gd`, touched `AGENTS.md` (ADR 0008).
8. **Dual-mode transport.** Multiplayer talks only to `MatchTransport`; Android APIs only through
   `AndroidBridge` (ADR 0004, ADR 0014).
9. **AI Telemetry & Screenshots.** Log with canonical IDs to `FlightRecorder` (`COPY FOR AI`) and
   refresh `docs/screenshots/*.png` via `./scripts/capture-screenshots.sh` (windowed, Mac) when
   visuals change (ADR 0007).
10. **Git & Obtainium Releases (ADR 0010).** Commit messages `feat: T-XXX ...` / `fix: T-XXX ...` /
    `docs: ...` (feed release notes). Push or tag only when the owner asks.

## Definition of Done (every task)

- [ ] Full `./scripts/verify.sh` green (version pin, boundaries, script load, unit + sim tests, Kotlin plugin, APK, manifest).
- [ ] Visual/UI changes verified via screenshots; `README.md` PNGs refreshed & inspected if affected.
- [ ] Subsystem `AGENTS.md` (`< 60` lines, incl. Public API) updated for every folder touched.
- [ ] New `.uid` / `.import` files committed; new decision → ADR.
- [ ] Task marked `done` in `docs/tasks/README.md` and `docs/STATUS.md` in the same commit; next task `ready`.

## Environment & Key Commands

- **Godot 4, exact version pinned in `.godot-version`** (≥ 4.5, Jolt, Android Gradle build template; ADR 0013)
  + **JDK 21** + **Android SDK** (`minSdk 26`; `targetSdk 36` if the template supports it; ADR 0014).
- `./scripts/verify.sh` · `./scripts/verify.sh --quick` · `./scripts/android-env.sh` ·
  `./scripts/capture-screenshots.sh` · `./scripts/pull-bug-report.sh [--package …]`.
- Android packages: `io.carwars.game` (release / Obtainium) · `io.carwars.game.debug` (debug / CI).
