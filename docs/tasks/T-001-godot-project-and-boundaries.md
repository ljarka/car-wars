# T-001 — Pinned Godot 4 CLI, Jolt, Strict Typing, Scene Test Runner & `check-boundaries.sh`

- **Status:** ready
- **Read first (context budget):** [specs/tech-stack.md](../../specs/tech-stack.md), [ADR 0001](../decisions/0001-godot4-text-first-engine.md), [ADR 0002](../decisions/0002-arcade-raycast-rigidbody-physics.md) (items 3, 4, 7), [ADR 0006](../decisions/0006-headless-verify-and-subsystem-boundaries.md), [ADR 0008](../decisions/0008-context-hygiene-and-plugin-registries.md), [ADR 0013](../decisions/0013-pinned-toolchain-jolt-gradle-and-windowed-captures.md)
- **Touch ONLY:** `.godot-version`, `specs/tech-stack.md` (version line), `game/project.godot`, `game/*/AGENTS.md`, `game/translations/strings.csv`, `game/ui/boot_placeholder.tscn`, `game/tests/`, `scripts/check-boundaries.sh`, `scripts/verify.sh`, `scripts/lib/`, `scripts/known-engine-noise.txt`

## Goal
Pin the engine, create the `game/` skeleton with strict typing, Jolt, physics interpolation and the
fixed collision layers, and build a test/verify pipeline that **cannot be silently green**.

## Requirements
1. Install one explicit **stable patch-level** Godot 4.x (≥ 4.5) via Homebrew if absent; write it to
   `.godot-version` and `specs/tech-stack.md` (no "latest" auto-updates). `verify.sh` fails if
   `godot --version` differs.
2. `game/project.godot`: `mobile` renderer, Jolt (`physics/3d/physics_engine`), `60` physics ticks,
   `physics/common/physics_interpolation = true`, `1920x1080` `sensor_landscape`, all ADR 0006
   warnings, the 7 named 3D physics layers of ADR 0002, Android sensors enabled if the version has
   `input_devices/sensors/enable_*`. Empty `[autoload]`/`[input]` sections for later tasks.
3. Subsystem folders (`config`, `core`, `sim`, `vehicles`, `arenas`, `input`, `net`, `ui`, `platform`,
   `assets`, `translations`, `tests`), each with `<dir>/AGENTS.md` (`< 60` lines) using the 4
   headings `Scope`, `Files`, `Public API`, `Tests` (ADR 0008).
4. `strings.csv` (`keys,en,pl`) + `game/ui/boot_placeholder.tscn` as main scene.
5. Test runner = `game/tests/runner/test_runner.tscn` + `.gd` (ADR 0006): loads every `.gd` first
   (including `addons/carwars_nearby/*.gd` once present, skipping `tests/fixtures/`), discovers
   `tests/unit/test_*.gd` and `tests/sim/test_*.gd` (`--unit` / `--sim` args), supports `await` of
   physics frames, per-test tick budget, exit code via `get_tree().quit(code)`.
   Tests: `tests/unit/test_smoke.gd`, `tests/unit/test_runner_self_check.gd` (detects the broken
   fixture in `tests/fixtures/`, which the normal load skips).
6. **Engine spike test** `tests/sim/test_engine_time_scale.gd` (`--fixed-fps 60`): with
   `Engine.time_scale = 0.25` assert `state.step == 1.0 / 60.0` (constant) and physics ticks per
   real frame drop to `~0.25` (≈ 15 ticks over 60 frames); a falling `RigidBody3D` covers the same
   distance in *simulation* time at `1.0` and `0.25`. If any assertion fails, stop and update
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

## Done when
- `./scripts/verify.sh --quick` exits `0` in `< 30 s`; deliberately adding a parse error or a
  `push_error` in a test makes it exit non-zero (checked manually, then reverted).
- `./scripts/verify.sh --windowed-smoke` passes locally on macOS.
- All generated `.uid`/`.import` files committed; `T-001` marked `done`, `T-002` `ready`.
