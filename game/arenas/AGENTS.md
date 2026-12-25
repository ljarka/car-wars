# game/arenas

## Scope
Prefabs, sandbox, `arena_builder.gd`, `ArenaRegistry`, one folder per arena with
`layout.json` + small `<id>.tscn` (ADR 0008 item 2; `check-boundaries.sh` requires the JSON in
every arena folder except `prefabs/`).

## Files
- `prefabs/` — `ramp.tscn` (low edge at origin, rises 2.5 m over 10 m along -Z, 8 m wide),
  `wall.tscn` (40 x 3 x 1 m), `pillar.tscn` (r 1.2 m, 5 m), `crate_pad.tscn` (visual pad +
  `CrateSpawn` marker, no crate of its own — `PickupPad` shows it; no collision yet), `barn.tscn` (ADR 0017: 10 x 14 m drive-through barn,
  6 m lane door to door, box colliders), `open_container.tscn` (drive-through container, 5.4 x 4.25 m clear), `water_pool.tscn` (`WaterZone` r 5.4 m + pond visual), `conveyor_belt.tscn` (`ConveyorBelt`, 20 x 3.6 m, moves cars along local -Z; T-035).
  Visuals from `assets/generated/arena_kit|farm_kit/`; shapes on layer `world`.
- `layout_schema.gd` (`LayoutSchema`, T-015) — `layout.json` keys + validation against the §7.1
  contract (`validate(layout, contract)`), material / prefab name maps, `load_file`, `vec3`.
- `arena_builder.gd` (`ArenaBuilder`), `arena_decor.gd` (`ArenaDecor`: colliders, `roads`, beacons), `kaykit_props.gd` (`KaykitProps`: KayKit colliders + knockable cones/balls), `scenery_batcher.gd`, `scenery_animator.gd`.
- `arena_registry.gd` (`ArenaRegistry`) — `DESERT_CANYON`..`EDUCATION_TOWN` + runtime packs (`pack/`):
  `ids(include_packs)`, `all_ids()`, `pack_ids()`, `register_pack`, `instantiate(id)`.
- `desert_canyon/` — `desert_canyon.tscn` + `.gd` (`DesertCanyon`, `arena:desert_canyon`) + `layout.json`
  (164x164 m, central + 2 flanking mesas, 4 pillars, 18 barrels, 2 pumps, joshua trees & desert bushes).
- `scrapyard_ring/` — `scrapyard_ring.tscn` + `.gd` (`ScrapyardRing`, `arena:scrapyard_ring`) + `layout.json`
  (164x164 m, sunken pit + 4 ramps, raised ring + 4 Boost Pads, 3D containers, gantries, cranes, trees/bushes).
- `rooftop_helipad/` — `rooftop_helipad.tscn` + `.gd` (`RooftopHelipad`, `arena:rooftop_helipad`,
  `fall_off_zone`, `setup_hazards`) + `layout.json` (148x148 m dusk roof, bordered `H` pad, 2 side decks,
  4 corner ramps, solar HVACs, rooftop planters, 28 guardrails, 14 barrels, dense skyline).
- `education_town/` — `.tscn` + `.gd` (`EducationTown`, `EducationTownZones`, `EducationTownTower`, `BowlingPin`, T-055) + `layout.json` from
  `tools/assets/education_town/make_layout.py`: 300x300 m `missions_only` town (zones 3, 4, 6, 8, 10, 11; `balloon_lift`).
- Downloadable arena packs (`pack/`): `ArenaLibrary` + `tools/vehicle_packs/arenas_src/warsaw_bemowo/` (Warsaw Bemowo packaged as a downloadable pack; all mechanics built-in).
- `prairie_farm/` — `prairie_farm.tscn` + `.gd` (`PrairieFarm`, `arena:prairie_farm`) + `layout.json`
  (164x164 m, 3 drive-through barns, 4 ponds, 2 jump berms, oak/pine groves, green bushes, silos/windmills).
- `frost_pass/` — `frost_pass.tscn` + `.gd` (`FrostPass`, `arena:frost_pass`, T-057), `snowfall.gd`, `layout.json` from `tools/assets/alpine_kit/make_layout.py`
  (railway on Z = 0, frozen lake `ice_zone.tscn`, 2 bridges, tunnels, chalets; `Train` node + `setup_hazards`, T-058).
- `paradise_island/` (`ParadiseIsland`, T-060; `seagulls.gd`, `sea_sounds.gd`), `layout.json` from `tools/assets/island_kit/make_layout.py`; `ground.heightmap` → `heightmap_ground.gd`.
- `sandbox/` — `sandbox.tscn` + `sandbox.gd` (`Sandbox`, `arena:sandbox`, main scene),
  `layout.json` (spawns by slot), `sandbox_pause.tscn/.gd` (`PAUSE` / `DBG` buttons + panel;
  Controls ▸ opens the shared `ui/controls_submenu.tscn` page — tilt/stick toggle + gated Re-center),
  `sandbox_vehicles.gd` (`SandboxVehicles`, T-013: `TUNE → CAR` cycles the player's roster car +
  reloads; wires `REFILL SPECIAL`), `sandbox_world.gd` (`SandboxWorld`, T-034: test field or any
  `ArenaRegistry` arena, swapping Look/Ground/Props/Scenery), `local_input_driver.gd`.

## Public API
- `Sandbox`: `REF_ID`, `PLAYER_SLOT` (0), `TARGET_SLOT` (1), `spawn_points` (Array[Transform3D]),
  `get_car(slot) -> ChassisPhysics`, `set_car_driver(slot, driver)` / `get_driver(slot)` — a
  driver is any object with `next_input(car, sim_delta) -> PlayerInput` (`LocalInputDriver`,
  `DummyDriver`, later bot / net); `null` = no input. `boost_meter(slot)` (sandbox owns one
  `BoostMeter` per slot, emits `boost_activated` / `boost_denied`), `controller`, `camera`,
  `combat` (`CombatRig` + 5 sandbox pads incl. Golden Crate + `cycle_weapon` TUNE action), `hud`, `reset_cars()`,
  `set_paused(on)`. Android back toggles Pause; orientation locked while driving.
- Tilt neutral: auto-captured once the grip is plausible (|roll| <= `controls.gyro_max_tilt_deg`)
  and held within the deadzone for `controls.auto_center_settle_ms`; Pause -> Controls ▸ ->
  Re-center (enabled only while tilt steering is on).

## Tests
- `tests/sim/test_desert_and_props.gd`, `test_loopback_props.gd`, `test_education_town.gd`, `test_arena_pack.gd`,
  `tests/sim/test_all_arenas.gd`, `test_[loopback_]paradise_island.gd`; captures: `warsaw_preview.tscn`, `education_town_preview.tscn`.
- `tests/sim/test_sandbox.gd` (loads, 10 s drive, dummy circle, driver swap, auto-neutral), `test_sandbox_pick.gd`,
  `tests/sim/test_barn.gd`, `tests/sim/test_water.gd`, `tests/sim/test_loopback_water.gd`, `test_conveyor_belt.gd`.
- Farm look-dev: `res://tests/capture/farm_wide.tscn`, `farm_drive.tscn` (`--frames 215`).
- Look: `./scripts/capture-scene.sh res://arenas/sandbox/sandbox.tscn sb.png --frames 180`.
