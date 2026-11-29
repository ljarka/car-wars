# T-004 — `TuningConfig`, Clocks, Raycast `chassis_physics.gd`, Throttle & Chase Cam

- **Status:** queued (after T-003)
- **Read first (context budget):** [docs/tuning-panel.md](../tuning-panel.md), [ADR 0002](../decisions/0002-arcade-raycast-rigidbody-physics.md), [ADR 0009](../decisions/0009-live-tuning-panel-and-json-patch.md), [specs/game-design.md](../../specs/game-design.md) (§2.2, §3, §4.1)
- **Touch ONLY:** `game/config/default_tuning.json`, `game/config/tuning_schema.gd`, `game/core/tuning_config.gd`, `game/core/clocks.gd`, `game/core/throttle_state_machine.gd`, `game/sim/chassis_physics.gd`, `game/sim/chase_camera.gd`, `game/tests/test_chassis_and_tuning.gd`

## Goal
The data-driven `TuningConfig` foundation, explicit sim/real clocks, the `RigidBody3D` + 4-raycast
`chassis_physics.gd`, the `ThrottleStateMachine`, and the `SpringArm3D` chase camera — every
constant read from `TuningConfig`.

## Requirements
1. `default_tuning.json` + `tuning_schema.gd` + `TuningConfig` (`user://tuning_overrides.json`,
   `tuning_changed` signal, `export_diff_json()`, `import_patch_json()`, `reset_all()`).
2. `clocks.gd`: `SimClock` (scaled) and `RealClock` (unscaled `Time.get_ticks_msec()`) helpers.
3. `ThrottleStateMachine` (`REVERSE / STOP / DRIVE`, auto-throttle in `DRIVE`, Boost meter `0..100`,
   start `50`, cost `40`, `1.8 s` burst) per game-design §2.2.
4. `chassis_physics.gd` (Jolt): 4-raycast spring + damper, speed-scaled turning, lateral grip,
   auto-righting (`> 75°` for `0.8 s`), ramming impulse/damage with per-pair cooldown.
5. `chase_camera.gd` (`SpringArm3D`): live-reactive `camera.*` keys, Boost FOV kick, `add_trauma()`.
6. Headless `test_chassis_and_tuning.gd` (ground/ramp built in code): tuning diff/import/reset,
   acceleration, braking, reverse, boost, ramp jump, auto-righting, ramming.

## Done when
- `./scripts/verify.sh --quick` passes all tuning & physics assertions (`≤ 300` lines per `.gd`).
