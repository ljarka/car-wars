# game/vehicles

## Scope
`VehicleRegistry` + one self-contained folder per car (`prototype`, `crusher`,
`interceptor`, `bruiser`, `viper`). Adding a car never touches another (ADR 0008 item 4).

## Files
- `prototype/prototype_car.tscn` (`veh:prototype`): `ChassisPhysics` root (`vehicle_id =
  prototype`, collider built from `vehicles.prototype.*`), `Visual` (`prototype_visual.gd`) with
  `assets/generated/cars/prototype.glb` (combat-upgraded Kenney `sedan.glb`, x1.1, turned 180°),
  markers `HoodMount` (hood scoop top), `RoofMount` (roof), `TrunkMount` (trunk lid), `LeftMount` /
  `RightMount` (front fenders), `CompactorBay`.
  Weapon mounts sit ON the visible body surface (model space x1.1 minus `Visual.ride_height()`);
  every new car must place all five on its own body, or pods float. `prototype_visual.gd` moves
  every car-root `Marker3D` with the tuned ride height (authored for the default tuning).
- `prototype/prototype_visual.gd` — ride height from tuning, wheel spin, front-wheel steer
  (`vfx.wheel_steer_max_deg` / `vfx.wheel_steer_response`; PUPPET cars estimate it from their
  yaw rate), P1/P2 paint slot.
- `prototype/vehicle_info.gd` (`PrototypeCarInfo`: `REF_ID`, `SCENE`, `TUNING_PREFIX`).

## Public API
- Instance `PrototypeCarInfo.SCENE`; set `Visual.paint_slot` (0 = P1, 1 = P2) before adding it;
  `Visual.set_paint(color)`, `Visual.ride_height()`. Driving API: `game/sim/chassis/AGENTS.md`.

## Tests
- `tests/sim/test_sandbox.gd`, `tests/sim/test_wheel_steer.gd`; look: `./scripts/capture-scene.sh
  res://tests/capture/prototype_car_capture.tscn car.png --frames 90` (sits on its wheels),
  `res://tests/capture/wheel_steer_capture.tscn` (left / right steer, low front view).
