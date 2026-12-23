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
3. Claim the task first (`in progress (<agent>, <date>)` in the task table, committed alone).
   Once bootstrapped (T-001), run `./scripts/verify.sh --quick` while iterating and the full
   `./scripts/verify.sh` before marking a task done; it must stay green. Look at every scene/UI
   you write with `./scripts/capture-scene.sh <scene> <out.png>`.
4. Finish with the Definition of Done below; leave the next task `ready`.

## Where knowledge lives

| Need | Read |
|---|---|
| **Constitution (why, how, what next)** | [specs/mission.md](specs/mission.md), [specs/tech-stack.md](specs/tech-stack.md), [specs/roadmap.md](specs/roadmap.md) |
| **Game mechanics, vehicles, weapons, slow-mo, arenas** | [specs/game-design.md](specs/game-design.md) |
| **Local wireless 2P multiplayer protocol** | [specs/networking.md](specs/networking.md) |
| **Live Game-Feel `TUNE` Panel & `COPY DIFF JSON`** | [docs/tuning-panel.md](docs/tuning-panel.md) |
| **In-game AI Debug Overlay (`COPY FOR AI`) & canonical IDs; "fine on desktop, wrong on phone" (§6)** | [docs/debug-protocol.md](docs/debug-protocol.md) |
| **GitHub Actions Releases & Obtainium setup** | [docs/release-and-obtainium.md](docs/release-and-obtainium.md) |
| **What to do next, exactly** | [docs/tasks/README.md](docs/tasks/README.md) (`T-001`–`T-033`, 47 briefs incl. `a`/`b`/`c` parts) |
| **Architecture Decision Records (ADRs)** | [docs/decisions/README.md](docs/decisions/README.md) (`0001`–`0026`) |
| **Current status / per-task history** | [docs/STATUS.md](docs/STATUS.md) (short) · [docs/CHANGELOG.md](docs/CHANGELOG.md) (do not read whole) |
| **Subsystem scope, files & Public API (`< 60` lines each)** | `game/<dir>/AGENTS.md` (+ nested, e.g. `game/sim/chassis/AGENTS.md`), `android-plugin/AGENTS.md` |

## Repository & subsystem map

| Path | Scope | Built in |
|---|---|---|
| `game/config/` | `default_tuning.json` + `tuning_schema.json` (`sim`/`local` scopes) + `Tuning` autoload | T-004a/T-007b |
| `game/core/` | Pure `RefCounted`: `TuningConfig`, clocks, `PlayerInput`, `CarState`, gesture/gyro/touch/aim math, `FlightRecorder`, sim event schema, `SnapshotState`, net codec (4 files), profile | T-004a–T-022 |
| `game/sim/` | `Authority` (+ snapshot replication hooks), `HapticsDirector`, audio, `SlowMoDirector`; sub-folders with their own `AGENTS.md`: `chassis/`, `weapons/`, `specials/`, `pickups/`, `props/`, `vfx/`, `match/`, `bot/` | T-004b–T-025 |
| `game/vehicles/` | `VehicleRegistry` + prototype car + 4 isolated cars (**Crusher**, **Interceptor**, **Bruiser**, **Viper**) | T-007, T-013–T-014 |
| `game/arenas/` | Prefabs, sandbox, `arena_builder.gd` + `layout.json`, `ArenaRegistry`, 4 arenas | T-007, T-015–T-016b |
| `game/input/` | Gravity-based tilt, touch zones (left swipes / right fire), tilt-off pads, keyboard, orientation lock | T-005 |
| `game/net/` | `MatchTransport` (`Nearby`, `LAN`, `Loopback`), connection FSM, host/guest sessions, prediction + authority-follow, interpolation, lobby | T-008a–T-009, T-013b, T-022–T-024 |
| `game/ui/` | `DBG` overlay, **`TUNE` panel**, HUD (`ui/hud/`), Pause, menus, Garage, 2P Lobby | T-006b–T-023 |
| `game/platform/` | `AndroidBridge` autoload — the only code touching the `CarWarsNearby` singleton | T-002 |
| `game/assets/` | CC0 `.glb` kits, CC0 `.ogg`, `look/` (shared environment, palettes, `world_surface` shader), particle flipbooks + `LICENSE-ASSETS.md` | T-002/T-007c |
| `game/tests/` | Scene runner (`tests/runner/`), `tests/unit/`, `tests/sim/`, `tests/net_real/` (real sockets), `tests/support/` (loopback harness), `.gd.txt` fixtures, scene capture | T-001/T-021 |
| `android-plugin/` | Kotlin v2 plugin `CarWarsNearby`: Nearby `P2P_POINT_TO_POINT` + backpressure, haptics, multicast lock, files dir, display rotation, permission manifest | T-002/T-009/T-024 |

## Architecture & Context-Hygiene Rules

1. **Hard file-size caps (`scripts/check-boundaries.sh`, ADR 0008):**
   - `.gd` / `.kt` ≤ **300 lines**; `.tscn` / `.tres` default ≤ **250 lines** (ADR 0008 allowlist:
     root composition scenes may be ≤ **400** with blob rules still enforced); no inline array literal
     `> 64` elements, no inline meshes/hulls/textures.
   - Root `AGENTS.md` `< 140` lines; every subsystem / nested `AGENTS.md` `< 60` lines with
     `Scope`, `Files`, `Public API`, `Tests`.
2. **Zero magic gameplay numbers (ADR 0009).** All tunables live in `game/config/default_tuning.json`
   (+ schema). Specs give initial values; the JSON wins. Categories are `sim` (synced in 2P) or
   `local` (per device). Every timer declares its clock: `SimClock` or `RealClock` (ADR 0012).
3. **Time-scale safety (ADR 0002).** Slow-mo keeps `60` ticks per real second with
   `delta = time_scale / 60`: no per-tick impulses; sim time from scaled `delta`; never
   `Engine.time_scale = 0`; real-time UI uses `ignore_time_scale`. Car state is written from
   outside only through the chassis API (`queue_correction`, `apply_external_impulse`, `PUPPET`).
4. **Authority from day one (ADR 0015).** Every gameplay mutation is guarded by
   `Authority.is_authority` and announced with `Authority.emit(...)`; VFX/SFX/haptics/HUD react only
   to `sim_event` / replicated state. Every feature ships its snapshot writer + reader (Guest view)
   and its own `test_loopback_<feature>.gd`.
5. **Plug-in registries (`VehicleRegistry`, `WeaponRegistry`, `ArenaRegistry`).** Adding/editing one
   car, weapon, Special, or arena never touches the others (ADR 0008).
6. **100% text-driven & strictly typed.** `untyped_declaration = error`; generated `.uid`/`.import`
   files are committed (ADR 0001, ADR 0006).
7. **Shared files are append-only** and always allowed: `project.godot` sections, `strings.csv`,
   tuning JSONs, `sim_event_schema.gd`, `snapshot_state.gd`, `net_codec*.gd`, touched `AGENTS.md`
   (ADR 0008). The 300-line cap still applies: split when reached.
8. **Dual-mode transport.** Multiplayer talks only to `MatchTransport`; Android APIs only through
   `AndroidBridge` (ADR 0004, ADR 0014).
9. **AI Telemetry & Screenshots.** Log with canonical IDs to `FlightRecorder` (`COPY FOR AI`);
   inspect your own scenes with `./scripts/capture-scene.sh` (windowed, Mac, from T-001) and
   refresh `docs/screenshots/*.png` via `./scripts/capture-screenshots.sh` (from T-021) when
   visuals change (ADR 0007).
10. **One look (ADR 0016).** Every scene uses the shared environment + arena palette, the
    `world_surface` shader and the UI theme; particles are textured; captures are compared with
    `docs/screenshots/look-target/` (approved by the owner in T-007c). Missing assets are
    generated by committed scripts (`tools/assets/` → `./scripts/build-assets.sh`, scripted Blender
    allowed locally; outputs committed, CI never needs the tools).
11. **Git & Obtainium Releases (ADR 0010).** Commit messages `feat: T-XXX ...` / `fix: T-XXX ...` /
    `docs: ...` (feed release notes). Push or tag only when the owner asks ("ready to tag" in a
    brief is a report, not an instruction).

## Definition of Done (every task)

- [ ] Full `./scripts/verify.sh` green (version pin, boundaries, script + scene load, unit + sim + net tests, Kotlin plugin, APK, manifest).
- [ ] Visual/UI changes captured with `capture-scene.sh`, inspected and compared with the look target (ADR 0016); `README.md` PNGs refreshed if affected (from T-021).
- [ ] Gameplay feature: Guest view (snapshot reader) + `test_loopback_<feature>.gd` included.
- [ ] Subsystem `AGENTS.md` (`< 60` lines, incl. Public API) updated for every folder touched.
- [ ] New `.uid` / `.import` files committed; new decision → ADR.
- [ ] Task marked `done` in `docs/tasks/README.md`, hand-off note on top of `docs/CHANGELOG.md`,
      `docs/STATUS.md` (current state only, < 120 lines) refreshed — same commit; next task `ready`.

## Environment & Key Commands

- **Godot 4, exact version pinned in `.godot-version`** (≥ 4.5, Jolt, Android Gradle build template; ADR 0013)
  + **the JDK the pinned template declares** (17 for the pinned 4.8) + **Android SDK** (`minSdk 26`;
  `targetSdk 36` if the template supports it; ADR 0014). Install the editor with
  `./scripts/install-godot.sh`, never Homebrew.
- `./scripts/verify.sh` · `./scripts/verify.sh --quick` · `./scripts/android-env.sh` ·
  `./scripts/capture-scene.sh` · `./scripts/capture-screenshots.sh` ·
  `./scripts/pull-bug-report.sh [--package …]` · `./scripts/pull-crash-report.sh [--package …]` ·
  `./scripts/two-phone-probe.sh` · iPhone (Mac + Xcode): `./scripts/export-ios.sh --install`.
- Android packages: `io.carwars.game` (release / Obtainium) · `io.carwars.game.debug` (debug / CI).
- **Code intelligence (Serena MCP):** `.serena/project.yml` (`gdscript` + `kotlin`). Prefer Serena
  symbol tools over full-file reads/grep (`kotlin` LSP works headless for `android-plugin/`;
  `gdscript` LSP connects to a running Godot editor on TCP port `6005`, set in `ls_specific_settings`).
