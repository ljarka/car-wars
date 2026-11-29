# T-001 — Pinned Godot 4 CLI, Jolt, Strict Typing, `run_tests.gd` & `check-boundaries.sh`

- **Status:** ready
- **Read first (context budget):** [specs/tech-stack.md](../../specs/tech-stack.md), [ADR 0001](../decisions/0001-godot4-text-first-engine.md), [ADR 0006](../decisions/0006-headless-verify-and-subsystem-boundaries.md), [ADR 0008](../decisions/0008-context-hygiene-and-plugin-registries.md), [ADR 0013](../decisions/0013-pinned-toolchain-jolt-gradle-and-windowed-captures.md)
- **Touch ONLY:** `.godot-version`, `specs/tech-stack.md` (version line), `game/project.godot`, `game/*/AGENTS.md`, `game/translations/strings.csv`, `game/tests/`, `scripts/check-boundaries.sh`, `scripts/verify.sh`

## Goal
Install and **pin** the Godot 4 CLI, create the `game/` skeleton with strict static typing and Jolt
physics, build `run_tests.gd`, and enforce file-size & boundary rules via `scripts/check-boundaries.sh`
and `scripts/verify.sh --quick`.

## Requirements
1. Install the latest **stable** Godot 4.x (≥ 4.5) via Homebrew if absent; write the exact version
   (e.g. `4.5.1.stable`) to `.godot-version` and `specs/tech-stack.md`. `verify.sh` fails if
   `godot --version` does not match `.godot-version`.
2. `game/project.godot`: `mobile` renderer, `physics/3d/physics_engine = "Jolt Physics"`, `60 Hz`
   physics, `1920x1080` `sensor_landscape`, `untyped_declaration = 2` (and the other ADR 0006 warnings).
3. Subsystem folders (`config`, `core`, `sim`, `vehicles`, `arenas`, `input`, `net`, `ui`, `assets`,
   `translations`, `tests`), each with `<dir>/AGENTS.md` (`< 60` lines).
4. Initial `strings.csv` (`en`, `pl`) + placeholder main scene `game/ui/boot_placeholder.tscn`.
5. `game/tests/run_tests.gd` (`extends SceneTree`, discovers `test_*.gd`, supports awaiting physics
   frames, exits non-zero on failure) + `test_smoke.gd`.
6. `scripts/check-boundaries.sh`: `.gd`/`.kt` ≤ 300 lines, `.tscn`/`.tres` ≤ 250 lines, no inline
   blobs, `AGENTS.md` limits (root `< 140`, subsystem `< 60`), `game/core/` purity.
7. `scripts/verify.sh --quick` = boundaries + `godot --headless --import` + `run_tests.gd`.

## Done when
- `./scripts/verify.sh --quick` exits `0` in < 15 seconds; `T-001` marked `done`, `T-002` `ready`.
