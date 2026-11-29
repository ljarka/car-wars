# T-001 — Godot 4 CLI, Strict Typing, `run_tests.gd` & `check-boundaries.sh`

- **Status:** ready
- **Read first (context budget):** [specs/tech-stack.md](../../specs/tech-stack.md), [ADR 0001](../decisions/0001-godot4-text-first-engine.md), [ADR 0006](../decisions/0006-headless-verify-and-subsystem-boundaries.md), [ADR 0008](../decisions/0008-context-hygiene-and-plugin-registries.md)
- **Touch ONLY:** `game/project.godot`, `game/*/AGENTS.md`, `game/translations/strings.csv`, `game/tests/`, `scripts/check-boundaries.sh`, `scripts/verify.sh`

## Goal
Install/verify Godot 4 CLI (`godot --headless`), create the `game/` skeleton with strict static
typing (`untyped_declaration = error`), build `run_tests.gd`, and enforce file-size & boundary
rules via `scripts/check-boundaries.sh` and `scripts/verify.sh --quick`.

## Requirements
1. Ensure Godot 4.3+/4.4 CLI is available on `PATH` (install via Homebrew if absent; record exact version in `specs/tech-stack.md`).
2. Create `game/project.godot` (`mobile` renderer, `60 Hz` physics, `1920x1080` `sensor_landscape`, `untyped_declaration = 2`).
3. Create subsystem folders (`config`, `core`, `sim`, `vehicles`, `arenas`, `input`, `net`, `ui`, `assets`, `translations`, `tests`), each with `<dir>/AGENTS.md` (`< 60` lines).
4. Add initial `game/translations/strings.csv` (`en`, `pl`) + placeholder main scene `game/ui/boot_placeholder.tscn`.
5. Implement `game/tests/run_tests.gd` + `test_smoke.gd` exiting non-zero on failure.
6. Implement `scripts/check-boundaries.sh` enforcing `.gd`/`.kt` ≤ `300` lines, `.tscn`/`.tres` ≤ `250` lines, zero inline binary/vertex array blobs, `AGENTS.md` line limits, and `game/core/` purity.
7. Implement `scripts/verify.sh` (`--quick` runs boundaries + `godot --headless --import` + `run_tests.gd`).

## Done when
- `./scripts/verify.sh --quick` exits `0` in < 8 seconds; `T-001` marked `done` and `T-002` `ready`.
