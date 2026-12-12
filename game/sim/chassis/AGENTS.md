# game/sim/chassis

## Scope
Arcade raycast chassis (ADR 0002): `RigidBody3D` on Jolt + 4 suspension rays, forces/torques only
(no per-tick impulses), control modes for netcode (ADR 0012). Numbers: `driving.*` and
`vehicles.<vehicle_id>.*` via `Tuning` (live).

## Files
- `chassis_physics.gd` (`ChassisPhysics`) — composes the parts below; the only public entry point.
- `suspension.gd` (`Suspension`) — rays in `_integrate_forces`, mask `world`, from the body's
  centre height (a bottomed-out car still lifts itself), under the wheels (`wheel_half_*`), spring +
  damper per wheel + predictive inelastic bump stop (`driving.bump_*`).
- `drive_model.gd` (`DriveModel`) — throttle taper to target speed (lowered uphill:
  `driving.uphill_speed_loss` x sin grade, raised downhill: `downhill_speed_gain`), STOP brake/hold (boost overrides with `driving.boost_idle_throttle`), reverse cap,
  lateral grip / drift grip, speed-scaled yaw torque.
- `ram_detector.gd` (`RamDetector`) — closing speed from start-of-previous-tick velocities.
- `auto_righting.gd` (`AutoRighting`) — PD torque after `auto_right_angle_deg` for `delay_s`.
- `hover_model.gd` (`HoverModel`, T-053) — drone flight while `hovering`: 5 down rays hold
  `driving.hover_height_m`, slow sink (`hover_fall_mps`) with no ground, hovercraft drive (`hover_*`).
- `impact_probe.gd` (`ImpactProbe`) — cosmetic impact speed (look-ahead ray + contact delta-v).

## Public API
- `ChassisPhysics` (`vehicle_id`, default `prototype`): layer `vehicles`, mask
  `world|vehicles|barriers`; builds a `BodyShape` box from `vehicles.<id>.*` when the prefab has none.
- `set_input(PlayerInput)` — throttle lever (-1..1: drive share / 0 hold / brake then reverse) + steer (-1..1, +1 = right).
- `control_mode` = `ControlMode.AUTHORITATIVE | PREDICTED | PUPPET` (PUPPET = frozen kinematic).
- `capture_state() -> CarState`; `queue_correction(CarState, blend)` — applied in the next
  `_integrate_forces`; the written state **replaces that tick's integration**, i.e. after that
  tick the car *is* the (blended) target (extrapolate Host states by one tick if needed, T-008b).
- `apply_external_impulse(impulse, torque_impulse)` — once, next tick (callers check Authority).
- `set_puppet_state(CarState)` — PUPPET placement.
- 2P flags: `boosting`, `drive_scale`, `frozen_by_special`; read-only `drifting`.
- `forward_speed()`, `steer_input()` (visual front-wheel angle; stale in PUPPET), `grounded_corners()`, `tilt_deg()`, `sim_clock` (`SimClock`).
- `set_in_water(on)` / `in_water()` — from `WaterZone` (ADR 0017): top speed and grip scaled by
  `driving.water_speed_mult` / `water_grip_mult`, plus `driving.water_drag` on horizontal speed.
- `set_belt(provider, on)` / `ground_velocity()` — from `ConveyorBelt` (T-035): `DriveModel.apply`
  measures every speed relative to the moving ground (held car rides along, throttle adds to it).
- `hovering` (2P flag, snapshot `Flag.DRONE`; set by `DroneCrate`) / `hover_has_ground()`.
- signal `ram_detected(other, closing_speed, dmg)` — dmg to *this* car (mass-ratio scaled,
  capped, per-pair cooldown); damage is applied via `Authority` (T-010).
- signal `external_impulse_applied(impulse)` — every `apply_external_impulse`; `HostSession` flags
  `EXTERNAL_IMPULSE` for the Guest (T-011), so weapons just call the chassis API.
- signal `impact_detected(speed_mps)` — cosmetic contact delta-v >= 4 m/s (walls, pillars, cars).

## Tests
- `tests/sim/test_chassis.gd` (accel, brake/hold, reverse cap, boost, steering, ramp, auto-right,
  ram), `tests/sim/test_chassis_modes.gd` (time-scale 1.0 vs 0.25 flat 0.09 m / ramp 1.8 %,
  exact correction replay, PUPPET, one-shot impulse), `tests/sim/test_water.gd`, `test_barn.gd`,
  `test_drone_crate.gd`.
  Fixture: `tests/support/chassis_fixture.gd`.
- Look: `./scripts/capture-scene.sh res://tests/capture/chassis_ramp_capture.tscn ramp.png --frames 150`.
