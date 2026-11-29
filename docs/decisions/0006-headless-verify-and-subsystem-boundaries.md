# 0006 — Strict GDScript Typing, Subsystem Boundaries, and Headless `./scripts/verify.sh`

- Status: Accepted (amended by 0013; revised 2026-11-29: reliable failure detection, scene runner, test
  tiers; pass 4: scene/resource load check, `.gd.txt` fixtures, expected-error markers, real-socket
  tier, `capture-scene.sh`)
- Date: 2026-11-29

## Context

Typos and broken node paths in game scripts hide until a rare code path runs. Agents need
deterministic CLI failures. Two engine facts make a naive setup silently green:
- `godot --headless --import` does **not** compile every script and exits `0` even when some scripts
  have parse errors.
- A runtime script error in headless mode aborts only the current function; the process keeps
  running and can exit `0`. Running with `-d` instead blocks on the debugger prompt (hangs CI).

## Decision

1. **Strict GDScript settings in `game/project.godot`:**
   - `debug/gdscript/warnings/untyped_declaration = 2` (Error)
   - `debug/gdscript/warnings/inferred_declaration = 0`
   - `debug/gdscript/warnings/unsafe_property_access = 1`, `unsafe_method_access = 1`,
     `unsafe_call_argument = 1` (Warn)
2. **Test runner = a scene, not `-s`.** Tests start with
   `godot --headless --path game --fixed-fps 60 res://tests/runner/test_runner.tscn -- <args>` so
   autoloads (`Tuning`, `Authority`, …) exist exactly as in the game, and `--fixed-fps 60` makes
   every frame advance exactly `1/60 s` of game time as fast as the CPU allows (a 120 s bot round
   does not take 120 s). Under `--fixed-fps 60`, the runner switches `RealClock` into virtual mode
   (`+1000.0 / 60.0 ms` per frame) so real-time timers (network latency, slow-mo durations, `3-2-1`
   countdowns) advance deterministically without sleeping. The runner:
   - first `load()`s **every** `.gd` under `res://` (excluding third-party addons; our own
     `addons/carwars_nearby/*.gd` is parse-checked too) and fails if any returns `null` or
     `can_instantiate() == false` for a non-abstract script;
   - then `load()`s **every `.tscn` / `.tres`** and instantiates every scene once (freed
     immediately): hand-written scenes fail here on broken node paths, missing `ext_resource`s or
     invalid properties even when no test references them;
   - discovers `tests/unit/test_*.gd` (pure, fast) and `tests/sim/test_*.gd` (scene/physics/match);
   - exits with `get_tree().quit(failures > 0 ? 1 : 0)`; every sim test has a tick budget.
   - **Broken fixtures are not `.gd` files:** they live as `tests/fixtures/*.gd.txt` (invisible to
     the import scan and the exporter) and the self-test compiles them with
     `GDScript.new()` + `source_code` + `reload()`, expecting an error.
   - **Real-socket tier `tests/net_real/test_*.gd`** (ENet, UDP discovery): runs in a separate
     invocation **without** `--fixed-fps` and with the wall-clock `RealClock` (socket handshakes
     take real time and cannot be fast-forwarded), on OS-assigned ephemeral ports, each test
     `≤ 10 s`. Part of the full tier.
3. **`verify.sh` failure detection:** captures Godot stdout+stderr and fails when the output matches
   `SCRIPT ERROR|Parse Error|ERROR:` unless the line matches an entry in
   `scripts/known-engine-noise.txt` (each entry commented with the reason). Tests that provoke an
   error on purpose wrap the call in `TestLog.expect_errors_begin()` / `expect_errors_end(n)`,
   which print marker lines; the scan ignores lines between the markers and the runner fails if
   the number of errors differs from `n`. Every Godot invocation is wrapped in a portable timeout
   (no GNU `timeout` on macOS).
   - **Threshold tests carry margin:** statistical or tolerance assertions (bot win rates,
     prediction error, trajectories) must pass on both macOS arm64 and CI Linux x86_64 (floating
     point differs); they print their seeds and measured values, and CI is the reference.
4. **Portable shell:** `scripts/*.sh` run on macOS bash 3.2 and Ubuntu bash 5 — no `mapfile`,
   `declare -A`, `readarray`, `sed -i` without a backup suffix argument, or GNU-only `stat`/`date`.
5. **Executable boundary & hygiene checks (`scripts/check-boundaries.sh`):**
   - File-size caps and blob rule (ADR 0008); `AGENTS.md` caps: root `< 140`, subsystem `< 60` lines.
   - `game/core/` never references `Node`, `Node3D`, `Control`, `Engine.get_singleton`, or `get_tree`.
   - Only `game/platform/android_bridge.gd` may call `Engine.get_singleton("CarWarsNearby")`; every
     other script uses `AndroidBridge` (which no-ops on desktop/headless).
   - All `tr("...")` keys used in `game/ui/` exist in `game/translations/strings.csv` with non-empty
     `en` and `pl` columns.
   - No untracked `*.uid` / `*.import` after import (ADR 0001); `godot --version` matches `.godot-version`.
6. **Three tiers:**
   - `./scripts/verify.sh --quick` (target `< 30 s`): boundaries + import + script load + `tests/unit`.
   - `./scripts/verify.sh` (full): `--quick` + `tests/sim` + `tests/net_real` + `./gradlew -p
     android-plugin test assembleDebug assembleRelease` + headless debug APK export +
     merged-manifest checks (ADR 0014).
   - `./scripts/capture-scene.sh <res://scene.tscn> <out.png> [--frames N]` (local, windowed, from
     T-001): renders any scene to a PNG so agents can **look at** every 3D scene / UI they write
     from the first visual task on (ADR 0007).
   - `./scripts/verify.sh --windowed-smoke` (local): short windowed renderer smoke checks for
     UI/lifecycle/time-scale/disconnect behavior that headless mode cannot validate.
   - CI and `release.yml` always run the full tier; windowed smoke is required before marking done
     for tasks touching UI, physics presentation, time-scale transitions, or app lifecycle.

## Consequences

- Syntax, type, missing-resource, translation, and simulation regressions fail fast and loudly.
- Tasks run `--quick` while iterating and the full tier before marking done.

## How to verify it still holds

- `game/tests/unit/test_runner_self_check.gd` compiles a deliberately broken fixture
  (`game/tests/fixtures/broken_script.gd.txt`) and a broken scene fixture (`broken_scene.tscn.txt`)
  and asserts that the runner's checks detect both.
- `./scripts/verify.sh` runs in GitHub Actions on every push.
