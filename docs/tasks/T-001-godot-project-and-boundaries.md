# T-001 — Pinned Godot 4 CLI, Jolt, Strict Typing, Scene Test Runner & `check-boundaries.sh`

- **Status:** done (Claude Code, 2026-11-29)
- **Read first (context budget):** [specs/tech-stack.md](../../specs/tech-stack.md), [ADR 0001](../decisions/0001-godot4-text-first-engine.md), [ADR 0002](../decisions/0002-arcade-raycast-rigidbody-physics.md) (items 3, 4, 7), [ADR 0006](../decisions/0006-headless-verify-and-subsystem-boundaries.md), [ADR 0008](../decisions/0008-context-hygiene-and-plugin-registries.md), [ADR 0013](../decisions/0013-pinned-toolchain-jolt-gradle-and-windowed-captures.md)
- **Touch ONLY:** `.godot-version`, `specs/tech-stack.md` (version line), `game/project.godot`, `game/*/AGENTS.md`, `game/translations/strings.csv`, `game/ui/boot_placeholder.tscn`, `game/tests/`, `scripts/install-godot.sh`, `scripts/check-boundaries.sh`, `scripts/verify.sh`, `scripts/capture-scene.sh`, `scripts/lib/`, `scripts/known-engine-noise.txt`

## Goal
Pin the engine, create the `game/` skeleton with strict typing, Jolt, physics interpolation and the
fixed collision layers, and build a test/verify pipeline that **cannot be silently green**.

## Requirements
1. Choose one explicit **stable patch-level** Godot 4.x (≥ 4.5), write it to `.godot-version` and
   `specs/tech-stack.md`, and install exactly that build with `scripts/install-godot.sh` (official
   release zip into `~/.local/share/carwars-godot/<version>/`, reused by CI; **not** Homebrew,
   whose cask always follows the latest release). All scripts resolve the binary through
   `scripts/lib/`; `verify.sh` fails if its `--version` differs.
2. `game/project.godot`: `mobile` renderer, Jolt (`physics/3d/physics_engine`), `60` physics ticks,
   `physics/common/physics_interpolation = true`, `1920x1080` `sensor_landscape`, all ADR 0006
   warnings, the 8 named 3D physics layers of ADR 0002, Android sensors enabled
   (`input_devices/sensors/enable_gravity` / `enable_gyroscope` / `enable_accelerometer`),
   `application/config/quit_on_go_back = false`, immersive mode on. Empty `[autoload]`/`[input]`
   sections for later tasks.
3. Subsystem folders (`config`, `core`, `sim`, `vehicles`, `arenas`, `input`, `net`, `ui`, `platform`,
   `assets`, `translations`, `tests`), each with `<dir>/AGENTS.md` (`< 60` lines) using the 4
   headings `Scope`, `Files`, `Public API`, `Tests` (ADR 0008).
4. `strings.csv` (`keys,en,pl`) + `game/ui/boot_placeholder.tscn` as main scene.
5. Test runner = `game/tests/runner/test_runner.tscn` + `.gd` (ADR 0006): loads every `.gd` first
   (including `addons/carwars_nearby/*.gd` once present), then loads every `.tscn`/`.tres` and
   instantiates every scene once; discovers `tests/unit/test_*.gd`, `tests/sim/test_*.gd` and
   `tests/net_real/test_*.gd` (`--unit` / `--sim` / `--net-real` args; the last one is run by
   `verify.sh` in a separate invocation without `--fixed-fps`), supports `await` of physics frames,
   per-test tick budget, `TestLog.expect_errors_begin()/end(n)` markers, exit code via
   `get_tree().quit(code)`. Tests: `tests/unit/test_smoke.gd`,
   `tests/unit/test_runner_self_check.gd` (compiles `tests/fixtures/broken_script.gd.txt` and
   loads `broken_scene.tscn.txt` from text, asserting both are detected).
6. **Engine spike test** `tests/sim/test_engine_time_scale.gd` (`--fixed-fps 60`): with
   `Engine.time_scale = 0.25` assert that `60` frames run `60` physics ticks and
   `state.step == 0.25 / 60` (ADR 0002 item 3); a falling `RigidBody3D` covers the same distance
   in *simulation* time at `1.0` and `0.25` within `1%`. If any assertion fails, stop and update
   ADR 0002 before T-004b. *(Slow-mo pause/resume & disconnect restore tests live in T-012 where
   `SlowMoDirector` is built.)*
7. `scripts/check-boundaries.sh` + `scripts/verify.sh` (macOS bash 3.2 compatible, portable timeout
   in `scripts/lib/`): caps & blob rule, AGENTS headings/limits, `game/core/` purity, single
   `CarWarsNearby` access point, `tr()` keys, untracked `.uid`/`.import` check, stderr scan against
   `known-engine-noise.txt`. `--quick` = version + boundaries + import + load + `tests/unit`;
   full = `--quick` + `tests/sim` (Gradle/APK steps added in T-002). Keep ADR 0008's `.tscn/.tres`
   allowlist exception enforced from `check-boundaries.sh`.
8. Add `./scripts/verify.sh --windowed-smoke` (local, non-CI): short windowed checks for
   renderer-dependent UI/lifecycle/time-scale behavior that `--headless` cannot validate.
9. **Agent eyes:** `scripts/capture-scene.sh <res://scene.tscn> <out.png> [--frames N]` +
   `game/tests/capture/capture_scene.tscn` (+ `.gd`): runs windowed (`--rendering-method mobile`,
   `--fixed-fps 60`, `1280x720`), instantiates the scene, waits N frames, saves the viewport PNG
   (default dir: gitignored `.captures/`); fails on a missing, `< 20 KB` or single-color image
   (ADR 0007). Prove it on a throw-away lit cube scene.
10. `check-boundaries.sh` accepts nested `AGENTS.md` files (ADR 0008 item 6): every `AGENTS.md`
    under `game/` and `android-plugin/` is `< 60` lines with the four headings.

## Done when
- `./scripts/verify.sh --quick` exits `0` in `< 30 s`; deliberately adding a parse error or a
  `push_error` in a test makes it exit non-zero (checked manually, then reverted).
- `./scripts/verify.sh --windowed-smoke` passes locally on macOS; `capture-scene.sh` produces a
  PNG the agent has opened and looked at.
- All generated `.uid`/`.import` files committed; `T-001` marked `done`, `T-002` `ready`.

## Hand-off notes (2026-11-29)
- Pinned **`4.6.3-stable`**. ADR 0002 spike holds on 4.6.3 + Jolt: `60` ticks per `60` frames at
  `0.25x`, `state.step = 0.25/60`; fall distance over `2 s` sim differs by `0.62 %` (semi-implicit
  Euler, `dt/2T`), velocity is exact — use ≥ `2 s` windows for trajectory tolerances.
- A broken `parent=` path in a `.tscn` only produces an engine **WARNING**; `LoadChecker` therefore
  fails scenes on warnings too. The runner counts errors in-process through an engine `Logger`.
- Immersive mode is an Android export-preset option in 4.6 (`screen/immersive_mode`, T-002);
  `project.godot` sets `display/window/size/mode.android=3` (fullscreen).
- `RealClock` virtual mode in the runner is deferred to T-004a (the clock does not exist yet).
