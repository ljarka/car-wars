# T-004b — Split Raycast Chassis Physics & Slow-Mo-Safe Chase Camera

- **Status:** queued (after T-004a)
- **Read first (context budget):** [ADR 0002](../decisions/0002-arcade-raycast-rigidbody-physics.md), [specs/game-design.md](../../specs/game-design.md) (§4.1, §10), `game/config/AGENTS.md`, `game/core/AGENTS.md`, `game/sim/AGENTS.md`
- **Touch ONLY:** `game/sim/chassis/` (`chassis_physics.gd`, `suspension.gd`, `drive_model.gd`, `ram_detector.gd`, `auto_righting.gd`), `game/sim/chase_camera.gd`, `game/tests/sim/test_chassis.gd`, shared files

## Goal
Implement the split `RigidBody3D` + 4-ray arcade chassis that obeys the Godot 4 `Engine.time_scale`
rules and the chase camera that stays smooth at 60/120 Hz during KO slow-mo.

## Requirements
1. Chassis (`game/sim/chassis/`, each file ≤ 300 lines): rays queried in `_integrate_forces` masking
   `world` only; forces/torques only (no per-tick impulses); speed-scaled turning, lateral grip,
   drift; `auto_righting` (`> 75°` for `0.8 s`, `SimClock`); `ram_detector` emits
   `ram_detected(other, closing_speed, dmg)` from **start-of-tick cached velocities** with per-pair
   cooldown (damage is applied later via `Authority`, T-006/T-012). Car body on `vehicles` layer.
2. `chase_camera.gd`: live `camera.*`, Boost FOV kick, `add_trauma()`, follows the car's
   interpolated transform, disables physics interpolation (`PHYSICS_INTERPOLATION_MODE_OFF`) on the
   camera rig, and performs its collision raycast (excluding own car) in `_process` using unscaled
   delta so slow-mo framing never stutters at `~13 Hz`.
3. Sim tests (`test_chassis.gd`, ground/ramp built in code): acceleration, braking, reverse, boost,
   ramp jump, auto-righting, ram detection, and **same trajectory in sim time at `time_scale` 1.0
   and 0.25** within tolerance.

## Done when
- `./scripts/verify.sh` green (`≤ 300` lines per `.gd`); `game/sim/AGENTS.md` lists the new Public API.
