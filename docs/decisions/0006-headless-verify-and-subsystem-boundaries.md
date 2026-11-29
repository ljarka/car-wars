# 0006 — Strict GDScript Typing, Subsystem Boundaries, and Headless `./scripts/verify.sh`

- Status: Accepted (amended by 0013)
- Date: 2026-11-29

## Context

In dynamically typed game scripts, typos and broken node paths often hide until a human happens to
trigger a rare code path at runtime. For Antigravity and Claude Code to iterate rapidly and safely
(just like in *Picfort* and *compose-cast*), errors must be caught deterministically from the CLI.

## Decision

1. **Strict GDScript compiler settings in `game/project.godot`:**
   - `debug/gdscript/warnings/untyped_declaration = 2` (Error)
   - `debug/gdscript/warnings/inferred_declaration = 0` (Allowed when explicit `:=` type is inferred)
   - `debug/gdscript/warnings/unsafe_property_access = 1` / `unsafe_method_access = 1`
2. **Executable boundary & hygiene checks (`scripts/check-boundaries.sh`):**
   - `game/core/` must never reference `Node3D`, `Control`, or `Engine.get_singleton("CarWarsNearby")`.
   - Only `game/net/nearby_match_transport.gd`, `game/input/gyro_input.gd`, and
     `game/sim/haptics_director.gd` may touch the `CarWarsNearby` Android singleton directly.
   - Every `AGENTS.md` stays under its line limit (root `< 140`, subsystem `< 60`, per ADR 0008).
   - All `tr("...")` keys used in `game/ui/` exist in `game/translations/strings.csv` (`en` and `pl`).
3. **Single verification script (`scripts/verify.sh`):**
   - `./scripts/verify.sh --quick`: `check-boundaries.sh` + `godot --headless` import/parse check +
     `godot --headless --path game -s res://tests/run_tests.gd`.
   - `./scripts/verify.sh`: `--quick` + `./gradlew -p android-plugin test assembleDebug` + headless
     Android debug APK export check.

## Consequences

- Syntax, type, broken resource path, missing translation key, and simulation regressions fail fast
  in < 5 seconds during `--quick` runs.

## How to verify it still holds

- `./scripts/verify.sh` runs in GitHub Actions CI and before every task commit.
