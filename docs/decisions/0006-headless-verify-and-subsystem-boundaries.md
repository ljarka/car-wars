# 0006 — Strict GDScript Typing, Subsystem Boundaries, and Headless `./scripts/verify.sh`

- Status: Accepted (amended by 0013; revised 2026-11-29: reliable failure detection, scene runner, test tiers)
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
   - first `load()`s **every** `.gd` under `res://` (excluding `tests/fixtures/` and third-party
     addons; our own `addons/carwars_nearby/*.gd` is parse-checked too) and fails if any returns
     `null` or `can_instantiate() == false` for a non-abstract script;
   - discovers `tests/unit/test_*.gd` (pure, fast) and `tests/sim/test_*.gd` (scene/physics/match);
   - exits with `get_tree().quit(failures > 0 ? 1 : 0)`; every sim test has a tick budget.
3. **`verify.sh` failure detection:** captures Godot stdout+stderr and fails when the output matches
   `SCRIPT ERROR|Parse Error|ERROR:` unless the line matches an entry in
   `scripts/known-engine-noise.txt` (each entry commented with the reason). Every Godot invocation is
   wrapped in a portable timeout (no GNU `timeout` on macOS).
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
   - `./scripts/verify.sh` (full): `--quick` + `tests/sim` + `./gradlew -p android-plugin test assembleDebug
     assembleRelease` + headless debug APK export + merged-manifest checks (ADR 0014).
   - `./scripts/verify.sh --windowed-smoke` (local): short windowed renderer smoke checks for
     UI/lifecycle/time-scale/disconnect behavior that headless mode cannot validate.
   - CI and `release.yml` always run the full tier; windowed smoke is required before marking done
     for tasks touching UI, physics presentation, time-scale transitions, or app lifecycle.

## Consequences

- Syntax, type, missing-resource, translation, and simulation regressions fail fast and loudly.
- Tasks run `--quick` while iterating and the full tier before marking done.

## How to verify it still holds

- `game/tests/unit/test_runner_self_check.gd` contains a deliberately broken fixture under
  `game/tests/fixtures/` (excluded from the normal load) that the runner's self-test must detect.
- `./scripts/verify.sh` runs in GitHub Actions on every push.
