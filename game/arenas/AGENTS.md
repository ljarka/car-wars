# game/arenas

## Scope
Prefabs, sandbox, `arena_builder.gd`, `ArenaRegistry`, one folder per arena with
`layout.json` + small `<id>.tscn` (ADR 0008 item 2; `check-boundaries.sh` requires the JSON in
every arena folder except `prefabs/`).

## Files
- `prefabs/` — `ramp.tscn` (low edge at origin, rises 2.5 m over 10 m along -Z, 8 m wide),
  `wall.tscn` (40 x 3 x 1 m), `pillar.tscn` (r 1.2 m, 5 m), `crate_pad.tscn` (visual pad +
  `CrateSpawn` marker, no crate of its own — `PickupPad` shows it; no collision yet), `barn.tscn` (ADR 0017: 10 x 14 m drive-through barn,
  6 m lane door to door, box colliders), `water_pool.tscn` (`WaterZone` r 5.4 m + pond visual).
  Visuals from `assets/generated/arena_kit|farm_kit/`; shapes on layer `world`.
- `layout_schema.gd` (`LayoutSchema`, T-015) — `layout.json` keys + validation against the §7.1
  contract (`validate(layout, contract)`), material / prefab name maps, `load_file`, `vec3`.
- `arena_builder.gd` (`ArenaBuilder`) — builds ground, terrain primitives (box / ramp wedge /
  cylinder on `world`), prefabs and visual-only scenery from a layout; reads spawns, pad and prop
  specs (for `CombatRig.setup(..., prop_specs)`), waypoints; `debug_draw` of the graph.
- `arena_registry.gd` (`ArenaRegistry`) — id -> `arena:` id, layout, scene, name key (`DESERT_CANYON`,
  `SCRAPYARD_RING`, `ROOFTOP_HELIPAD`, `PRAIRIE_FARM`).
- `desert_canyon/` — `desert_canyon.tscn` + `.gd` (`DesertCanyon`, `arena:desert_canyon`) + `layout.json`
  (plateau + 2 ramps, 4 pillars, 16 barrels, 2 pumps, 20 waypoints).
- `scrapyard_ring/` — `scrapyard_ring.tscn` + `.gd` (`ScrapyardRing`, `arena:scrapyard_ring`) + `layout.json`
  (sunken pit + 4 ramps + 8 pit barrels, raised ring + 4 Boost Pads, shipping containers, 25 waypoints).
- `rooftop_helipad/` — `rooftop_helipad.tscn` + `.gd` (`RooftopHelipad`, `arena:rooftop_helipad`,
  `fall_off_zone`, `setup_hazards`) + `layout.json` (dusk open roof, `H` pad, 4 corner ramps, HVACs,
  28 breakable guardrails, 12 barrels, 21 waypoints).
- `prairie_farm/` — `prairie_farm.tscn` + `.gd` (`PrairieFarm`, `arena:prairie_farm`) + `layout.json`
  (2 drive-through barns, 3 shallow ponds, 2 jump berms, silos/windmill/hay/ranch fences, 24 waypoints).
- `sandbox/` — `sandbox.tscn` + `sandbox.gd` (`Sandbox`, `arena:sandbox`, main scene),
  `layout.json` (spawns by slot), `sandbox_pause.tscn/.gd` (`PAUSE` / `DBG` buttons + panel),
  `sandbox_vehicles.gd` (`SandboxVehicles`, T-013: `TUNE → CAR` cycles the player's roster car +
  reloads; wires `REFILL SPECIAL`),
  `local_input_driver.gd` (`LocalInputDriver`).

## Public API
- `Sandbox`: `REF_ID`, `PLAYER_SLOT` (0), `TARGET_SLOT` (1), `spawn_points` (Array[Transform3D]),
  `get_car(slot) -> ChassisPhysics`, `set_car_driver(slot, driver)` / `get_driver(slot)` — a
  driver is any object with `next_input(car, sim_delta) -> PlayerInput` (`LocalInputDriver`,
  `DummyDriver`, later bot / net); `null` = no input. `boost_meter(slot)` (sandbox owns one
  `BoostMeter` per slot, emits `boost_activated` / `boost_denied`), `controller`, `camera`,
  `combat` (`CombatRig` + 5 sandbox pads incl. Golden Crate + `cycle_weapon` TUNE action), `hud`, `reset_cars()`,
  `set_paused(on)`. Android back toggles Pause; orientation locked while driving.
- Tilt neutral: auto-captured once the grip is plausible (|roll| <= `controls.gyro_max_tilt_deg`)
  and held within the deadzone for `controls.auto_center_settle_ms`; Pause -> Re-center.

## Tests
- `tests/sim/test_desert_and_props.gd`, `tests/sim/test_loopback_props.gd` (T-015),
  `tests/sim/test_all_arenas.gd` (T-016/T-016b: all 4 arenas, every edge, rooftop fall-off, 10 s drive);
  look: `tests/capture/{desert_canyon,scrapyard,rooftop,prairie}_*.tscn`.
- `tests/sim/test_sandbox.gd` (loads, 10 s drive, dummy circle, driver swap, auto-neutral),
  `tests/sim/test_barn.gd`, `tests/sim/test_water.gd`, `tests/sim/test_loopback_water.gd`.
- Farm look-dev: `res://tests/capture/farm_wide.tscn`, `farm_drive.tscn` (`--frames 215`).
- Look: `./scripts/capture-scene.sh res://arenas/sandbox/sandbox.tscn sb.png --frames 180`.
