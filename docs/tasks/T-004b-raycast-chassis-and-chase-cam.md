# T-004b — Split Raycast Chassis Physics & Slow-Mo-Safe Chase Camera

- **Status:** done (2026-11-30)
- **Read first (context budget):** [ADR 0002](../decisions/0002-arcade-raycast-rigidbody-physics.md), [specs/game-design.md](../../specs/game-design.md) (§4.1, §10), `game/config/AGENTS.md`, `game/core/AGENTS.md`, `game/sim/AGENTS.md`
- **Touch ONLY:** `game/sim/chassis/` (`chassis_physics.gd`, `suspension.gd`, `drive_model.gd`, `ram_detector.gd`, `auto_righting.gd`, `AGENTS.md`), `game/sim/chase_camera.gd`, `game/tests/sim/test_chassis.gd`, `game/tests/sim/test_chassis_modes.gd` (300-line cap split), `game/tests/support/chassis_fixture.gd`, `game/tests/capture/chassis_ramp_capture.*`, `game/sim/AGENTS.md`, `game/tests/AGENTS.md`, shared files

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

## Hand-off notes (2026-11-30)
- Measured (macOS arm64): 0→14 m/s in 2 s, settles 29.1/30 m/s; brake 27→0 in 2.6 s and holds;
  reverse -10.4/-10.5; boost 29→39 m/s; steer +1 → -100 °/s yaw; ramp 10×3 m → 1.8 s airtime,
  lands upright; auto-right from the roof in < 1.4 s; head-on ram closing 39 m/s → 20 dmg each.
- **Correction semantics:** a state written in `_integrate_forces` replaces that tick's
  integration → after the correction tick the car *is* the target (replay deviation 1.7e-7 m).
- Time-scale 1.0 vs 0.25: flat 0.09 m / 14 m; ramp + landing 2.0 m / 111 m (1.8 %, landing impact
  is step-sensitive) → tolerance 3 % of the path.
- Bugs found by the tests: (1) suspension rays started at the body bottom, so after a hard
  landing they began below the ground and the car lay on its belly → rays now start at the body
  centre; (2) the ramp fixture had a 0.2 m step at its foot that bounced the wheels at 1/60 s.
- Ram contacts in `_integrate_forces` were resolved by the previous step → closing speed uses
  the velocity cached at the start of the *previous* tick.
- Visuals are throw-away primitives; the look comes with T-007a/T-007c.
