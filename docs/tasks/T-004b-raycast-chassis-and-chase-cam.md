# T-004b — Split Raycast Chassis Physics & Slow-Mo-Safe Chase Camera

- **Status:** in progress (Claude Code, 2026-11-30)
- **Read first (context budget):** [ADR 0002](../decisions/0002-arcade-raycast-rigidbody-physics.md), [specs/game-design.md](../../specs/game-design.md) (§4.1, §10), `game/config/AGENTS.md`, `game/core/AGENTS.md`, `game/sim/AGENTS.md`
- **Touch ONLY:** `game/sim/chassis/` (`chassis_physics.gd`, `suspension.gd`, `drive_model.gd`, `ram_detector.gd`, `auto_righting.gd`, `AGENTS.md`), `game/sim/chase_camera.gd`, `game/tests/sim/test_chassis.gd`, shared files

## Goal
Implement the split `RigidBody3D` + 4-ray arcade chassis that obeys the Godot 4 `Engine.time_scale`
rules and the chase camera that stays smooth at 60/120 Hz during KO slow-mo.

## Requirements
1. Chassis (`game/sim/chassis/`, each file ≤ 300 lines): rays queried in `_integrate_forces` masking
   `world` only; forces/torques only (no per-tick impulses); speed-scaled turning, lateral grip,
   drift; `auto_righting` (`> 75°` for `0.8 s`, `SimClock`); `ram_detector` emits
   `ram_detected(other, closing_speed, dmg)` from **start-of-tick cached velocities** with per-pair
   cooldown (damage is applied later via `Authority`, T-010). Car body on `vehicles` layer, mask
   `world` + `vehicles` + `barriers`. Driven by `set_input(PlayerInput)`; stats from
   `vehicles.<id>.*` (test car: `vehicles.prototype`).
2. **Control modes (ADR 0002 item 9):** `control_mode` `AUTHORITATIVE` / `PREDICTED` / `PUPPET`,
   `capture_state() -> CarState`, `queue_correction(CarState, blend)` and
   `apply_external_impulse(impulse, torque_impulse)` (one-shot, authority only) — every external
   state write happens inside `_integrate_forces` through `state`; `PUPPET` = frozen kinematic
   with the transform set from outside. Flags the chassis needs for identical prediction
   (boosting, drifting, drive scale, frozen) are plain properties.
3. `chase_camera.gd`: live `camera.*`, Boost FOV kick, `add_trauma()`, follows the car's
   interpolated transform, disables physics interpolation (`PHYSICS_INTERPOLATION_MODE_OFF`) on the
   camera rig, and performs its collision raycast (excluding own car) in `_process` using unscaled
   delta so camera moves keep real-time speed during slow-mo.
4. Sim tests (`test_chassis.gd`, ground/ramp built in code): acceleration, braking, reverse, boost,
   ramp jump, auto-righting, ram detection, **equal trajectory in sim time at `time_scale` 1.0
   and 0.25 within an explicit tolerance** (flat + ramp), `capture_state` → `queue_correction`
   with blend `1.0` reproduces the state exactly, `PUPPET` follows a scripted transform, an
   external impulse changes velocity exactly once.

## Done when
- `./scripts/verify.sh` green (`≤ 300` lines per `.gd`); `game/sim/chassis/AGENTS.md` documents the
  Public API (indexed from `game/sim/AGENTS.md`); a `capture-scene.sh` PNG of the test car on a
  ramp has been inspected.
