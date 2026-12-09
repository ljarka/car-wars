# game/vehicles

## Scope
`VehicleRegistry` + one self-contained folder per car (`prototype`, `crusher`,
`interceptor`, `bruiser`, `viper`). Adding a car never touches another (ADR 0008 item 4).
`pack/`: runtime vehicle packs (ADR 0023, T-027a) — data-only cars on a roster base.

## Files
- `prototype/prototype_car.tscn` (`veh:prototype`): `ChassisPhysics` root (`vehicle_id =
  prototype`, collider built from `vehicles.prototype.*`), `Visual` (`prototype_visual.gd`) with
  `assets/generated/cars/prototype.glb` (combat-upgraded Kenney `sedan.glb`, x1.1, turned 180°),
  markers `HoodMount` (hood scoop top), `RoofMount` (roof), `TrunkMount` (trunk lid), `LeftMount` /
  `RightMount` (front fenders), `CompactorBay`.
  Weapon mounts sit ON the visible body surface (model space x1.1 minus `Visual.ride_height()`);
  every car **must** integrate a permanent built-in Machine Gun on `RightMount` (flush on the body,
  clear line of fire, never clipping wheels/jaws/roof) plus the other 4 mounts, a `DamageAnchor`
  marker for its engine bay, and `Visual.apply_damage_stage(stage)` for individual hull damage.
  `prototype_visual.gd` moves every car-root `Marker3D` with the tuned ride height.
- `prototype/prototype_visual.gd` — ride height from tuning, wheel spin, front-wheel steer
  (`vfx.wheel_steer_max_deg` / `vfx.wheel_steer_response`; PUPPET cars estimate it from their
  yaw rate), P1/P2 paint slot, delegates 5-stage physical hull damage to `prototype/damage_rig.gd`
  (`VehicleDamageRig`: `dmg_1..4` morph targets, `detach_1..3` bend/tear-off, Crusher's fixed
  side rails hidden only when WRECKED, paint wear, sag).
- `prototype/vehicle_info.gd` (`PrototypeCarInfo`: `REF_ID`, `SCENE`, `TUNING_PREFIX`).

- `vehicle_registry.gd` (`VehicleRegistry`, T-013) — id → scene, `veh:` id, tuning prefix, Special
  id + charges; `paint_trim.gd` (`PaintTrim`) — P1 / P2 paint colours.
- `crusher/crusher_car.tscn` (`veh:crusher`, `vehicles.crusher.*`): roster `crusher.glb` with the
  shared `prototype_visual.gd` (same node / material names), `Visual/CrusherJaws`
  (`crusher_jaws.gd`: hinged jaw plate, `jaws_anim.tres` open/close/snap/grind/release, amber
  strobes, crush sparks; driven by `compactor_grab`), the five mounts and `CompactorBay`
  (`0, 0.7, -3.5`, in front of the jaws). `crusher/vehicle_info.gd` (`CrusherCarInfo`).

- `pack/pack_manifest.gd` (`PackManifest`, format 1), `pack/pack_loader.gd` (`PackLoader`: folder
  scan, `packs.*` limits, `GLTFDocument`, registers physics + car), `pack/pack_visual_fit.gd`
  (`PackVisualFit`: model -> `Visual/Model`, nose -Z, length, ground; markers mapped base bounds ->
  pack bounds; base MG if missing). `damage_rig.gd`: model without `body` = dark wear overlay.

## Public API
- `VehicleRegistry.instantiate(id, paint_slot) -> ChassisPhysics` (preferred), `ids()`, `has(id)`,
  `ref_id(id)`, `tuning_prefix(id)`, `special_id(id)`, `special_charges(id)`, `name_key(id)`;
  packs (`pack.<id>`): `base_id(id)`, `is_pack`, `pack_ids()` (`ids()` = roster only),
  `pack_manifest(id)`, `pack_dir(id)`, `register_pack` / `unregister_pack`.
- `PackLoader.scan(root = PACKS_DIR) -> {folder: problems}`, `load_pack(dir) -> problems`,
  `unload(vehicle_id)`; `PackVisualFit.model_aabb(node)`.
  `PaintTrim.color(slot)`. Crusher jaws: `CrusherJaws.bind(authority, slot)` (by `CompactorSpecial`).
- Instance `PrototypeCarInfo.SCENE`; set `Visual.paint_slot` (0 = P1, 1 = P2) before adding it;
  `Visual.set_paint(color)`, `Visual.ride_height()`. Driving API: `game/sim/chassis/AGENTS.md`.

## Tests
- `tests/unit/test_vehicle_pack.gd`, `tests/sim/test_vehicle_pack.gd` (fixtures:
  `tests/support/pack_fixture.gd`); look `tests/capture/vehicle_pack_capture.tscn`.
- `tests/sim/test_crusher_compactor.gd` (registry, mounts); look `tests/capture/crusher_still.tscn`.
- `tests/sim/test_sandbox.gd`, `tests/sim/test_wheel_steer.gd`; look: `./scripts/capture-scene.sh
  res://tests/capture/prototype_car_capture.tscn car.png --frames 90` (sits on its wheels),
  `res://tests/capture/wheel_steer_capture.tscn` (left / right steer, low front view).
