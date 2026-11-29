# T-004 — `TuningConfig`, Clocks, Raycast Chassis, Throttle & Chase Cam

- **Status:** queued (after T-003)
- **Read first (context budget):** [docs/tuning-panel.md](../tuning-panel.md) §1 & §4, [ADR 0002](../decisions/0002-arcade-raycast-rigidbody-physics.md), [ADR 0009](../decisions/0009-live-tuning-panel-and-json-patch.md), [specs/game-design.md](../../specs/game-design.md) (§2.2, §3, §4.1), `game/core/AGENTS.md`, `game/sim/AGENTS.md`
- **Touch ONLY:** `game/config/` (`default_tuning.json`, `tuning_schema.json`, `tuning.gd`), `game/core/tuning_config.gd`, `game/core/clocks.gd`, `game/core/throttle_state_machine.gd`, `game/sim/chassis/` (`chassis_physics.gd`, `suspension.gd`, `drive_model.gd`, `ram_detector.gd`, `auto_righting.gd`), `game/sim/chase_camera.gd`, `game/tests/unit/test_tuning_config.gd`, `game/tests/unit/test_throttle.gd`, `game/tests/sim/test_chassis.gd`, shared files

## Goal
The data-driven tuning foundation, explicit clocks, the split `RigidBody3D` + 4-ray chassis that
obeys the time-scale rules, the throttle state machine, and the chase camera — every constant from
`TuningConfig`.

## Requirements
1. `tuning_schema.json` + `default_tuning.json` (categories & scopes per ADR 0009) + `TuningConfig`
   (`RefCounted`: load, validate, coerce types, overrides at `user://tuning_overrides.json`,
   `export_diff_json()`, `import_patch_json()` with all-or-nothing validation, `reset_tab()`,
   `reset_all()`, `sim_defaults_hash()`, `session_config(host_diff)`) + `Tuning` autoload emitting
   `tuning_changed(key, value)` (debounced save on `RealClock`).
2. `clocks.gd`: `SimClock` (accumulates scaled `delta`) and `RealClock` (`Time.get_ticks_msec()`).
3. `ThrottleStateMachine` (`REVERSE / STOP / DRIVE`, auto-throttle in `DRIVE`, Swipe Down rule with
   `2.0 m/s`) + Boost meter (`0..100`, start `50`, cost, recharge, drift bonus, duration on `SimClock`);
   the meter is a separate class so the Host can own it in 2P (ADR 0012).
4. Chassis (`game/sim/chassis/`, each file ≤ 300 lines): rays queried in `_integrate_forces` masking
   `world` only; forces/torques only (no per-tick impulses); speed-scaled turning, lateral grip,
   drift; `auto_righting` (`> 75°` for `0.8 s`, `SimClock`); `ram_detector` emits
   `ram_detected(other, closing_speed, dmg)` from **start-of-tick cached velocities** with per-pair
   cooldown (damage is applied later via `Authority`, T-006/T-012). Car body on `vehicles` layer.
5. `chase_camera.gd` (`SpringArm3D`, excludes own car): live `camera.*`, Boost FOV kick,
   `add_trauma()`, follows the interpolated transform.
6. Tests: unit (schema ↔ defaults consistency, type coercion, diff/import/reset, hash stability,
   session config, throttle transitions, boost meter); sim (ground/ramp built in code: acceleration,
   braking, reverse, boost, ramp jump, auto-righting, ram detection, **same trajectory in sim time
   at `time_scale` 1.0 and 0.25** within tolerance).

## Done when
- `./scripts/verify.sh` green (`≤ 300` lines per `.gd`); `game/config/AGENTS.md`, `game/core/AGENTS.md`
  and `game/sim/AGENTS.md` list the new Public API.
