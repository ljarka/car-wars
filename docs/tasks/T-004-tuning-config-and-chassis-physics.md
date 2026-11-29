# T-004 — `TuningConfig` (`default_tuning.json`), Raycast `chassis_physics.gd` & Throttle

- **Status:** queued (after T-003)
- **Read first (context budget):** [docs/tuning-panel.md](../tuning-panel.md), [ADR 0002](../decisions/0002-arcade-raycast-rigidbody-physics.md), [ADR 0009](../decisions/0009-live-tuning-panel-and-json-patch.md)
- **Touch ONLY:** `game/config/default_tuning.json`, `game/config/tuning_schema.gd`, `game/core/tuning_config.gd`, `game/core/throttle_state_machine.gd`, `game/sim/chassis_physics.gd`, `game/tests/test_chassis_and_tuning.gd`

## Goal
Create the data-driven `TuningConfig` foundation (`default_tuning.json` + local overrides + diff
patch export/import) and build the `RigidBody3D` + 4-raycast `chassis_physics.gd` & `ThrottleStateMachine`
reading 100% of their constants from `TuningConfig`.

## Requirements
1. `default_tuning.json` + `tuning_schema.gd` + `TuningConfig` (`user://tuning_overrides.json`, `tuning_changed` signal, `export_diff_json()`, `import_patch_json()`, `reset_all()`).
2. `ThrottleStateMachine` (`REVERSE / STOP / DRIVE` + `Boost` meter `0..100`, cost `40`, `1.8 s` burst).
3. `chassis_physics.gd`: 4-raycast spring + damper suspension, speed-scaled turn torque, lateral grip curve, upside-down auto-righting (`> 75°` for `0.8 s`), and velocity-scaled ramming impulse/damage.
4. Headless `test_chassis_and_tuning.gd`: verify tuning diff/import/reset + acceleration, braking, reverse, boost, ramp jump, auto-righting, and ramming.

## Done when
- `./scripts/verify.sh --quick` passes all tuning & physics assertions (`≤ 300` lines per `.gd`).
