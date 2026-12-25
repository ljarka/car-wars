# game/sim/props

## Scope
Static arena hazards and props with gameplay effect (specs/game-design.md §7.1): barrels, gas
pumps, guardrails, fall-off zones (T-015), shallow water (ADR 0017). Props are never pushed.

## Files
- `water_zone.gd` (`WaterZone`) — `Area3D` (layer `hazards`, mask `vehicles`) that calls
  `ChassisPhysics.set_in_water(true/false)` on enter/exit. Prefab: `arenas/prefabs/water_pool.tscn`
  (cylinder r 5.4 m + `farm_kit/pond.glb`).
- `destructible_prop.gd` (`DestructibleProp`) — tactical `"fuel_barrel"` and `"gas_pump"` props:
  hitscan/projectile/ram damage, blast + impulse, staggered chain explosions, hidden pickup reveal
  (`weapons.barrel_*` / `pump_*` / `prop_*` / `blast_*`, `sim`). `prop_visual.gd` (`PropVisual`) — meshes; `barrel_batch.gd` (`BarrelBatch`, T-061) draws all intact barrels at once.
  Barrels sit on `props` only (cars pass into them; any touch detonates), pumps are solid.
- `breakable_guardrail.gd` (`BreakableGuardrail`) — rail on `barriers` + `props`; breaks before contact
  at `weapons.guardrail_break_speed_mps` (sensor `guardrail_sensor_m`) or by damage (`guardrail_hp`).
- `knockable_lamp.gd` (`KnockableLamp`, T-047) — Warsaw lamp post on `world` + `props`: solid when slow,
  topples away from the car at `weapons.lamp_break_speed_mps` or by damage (`lamp_hp`); event `pos` = 1 m toward the fall.
- `prop_factory.gd` (`PropFactory`) — builds a prop per layout spec; shared car blast + neighbour-blast damage.
- `destructible_station.gd` (`DestructibleStation`, T-048) — Desert gas station (`world` + `props`): weapon /
  ram / nearby-blast damage walks the car's 5 stages (`station_visual.gd`), 0 HP = big multi-burst blast + ruin.
- `smashable_hay_bale.gd` (`SmashableHayBale`) — Prairie Farm hay bale on `props` only; cars drive
  through and burst it into straw chunks (`weapons.hay_bale_hp`, synced via `intact_props_mask`).
- `oil_slick.gd` (`OilSlick`, T-049) — Scrapyard puddle (`hazards`): entering car skids (`ChassisPhysics.oil_slip`,
  `driving.oil_*`) + speed-scaled yaw kick; derived per peer like `WaterZone`. Prefab `arenas/prefabs/oil_slick.tscn`.
- `ice_zone.gd` (`IceZone`, T-057) — Frost Pass lake (`hazards`, ellipse `size_m`): `ChassisPhysics.set_on_ice`,
  `driving.ice_*`; per peer like `WaterZone`. `ocean.gd` (`Ocean`, T-060) — sea `WaterZone` + surface mesh.
- `train.gd` (`Train`, T-058) + `train_schedule.gd` (`TrainSchedule`, pure timetable), `train_visual.gd`, `rail_warning.gd` — Frost Pass
  train on the world clock: `train.*` (`sim`), one hit per pass, sideways throw on every peer. Prefab `arenas/prefabs/train.tscn`, group `trains`.
- `garage_door.gd` (`GarageDoor`, T-033) — solid roll-up car park door (`AnimatableBody3D`, `world`):
  rolls up while a car is within `weapons.garage_door_range_m` (`sim`), derived per peer like
  `WaterZone`. Prefab `arenas/prefabs/garage_door.tscn`. Public: `openness`, `range_override_m`.
- `conveyor_belt.gd` (`ConveyorBelt`, T-035) — `hazards` `Area3D` over a lane-wide belt; overlapping
  cars drive on moving ground (`ChassisPhysics.set_belt`) along its local -Z at
  `driving.conveyor_speed_mps` (`sim`); derived per peer like `WaterZone`. Prefab `arenas/prefabs/conveyor_belt.tscn`
  (shader `assets/look/conveyor_belt.gdshader`, scrolling chevrons). Public: `belt_velocity()`, `cars_inside()`.
- `car_lift.gd` (`CarLift`, T-036/T-037) — platform street → tower roof; Solo local cycle, 2P `Authority.world_tick()`. Prefab `car_lift.tscn`.
- `fall_off_zone.gd` (`FallOffZone`) — `hazards` box: `rooftop_fall_damage`, nearest free spawn,
  `fall_invuln_s`, event `fall_off_respawn`; keep its top below `weapons.compactor_fall_y`.

## Public API
- `WaterZone.cars_inside() -> int`. Effect lives in the chassis (`driving.water_speed_mult`,
  `driving.water_grip_mult`, `driving.water_drag`, all `sim`). Static geometry: Host and Guest
  derive the same wet state, nothing is replicated (ADR 0017).
- `DestructibleProp`: `setup(kind, index, pos, cars, hulls, explosions, auth, reveal_pad)`, `teardown()`,
  `reset_round()`, `apply_prop_damage(amount, source)` / `trigger_chain(delay_s)` (authority only),
  `destroyed`, `is_presented_destroyed()`, static `blast_falloff(...)`, `blast_velocity(diff, mag)`.
  Event `prop_destroyed` (`prop_id` = index, `kind`, `pos`) drives the blast on every peer; snapshot
  `intact_props_mask` bit `prop_index` is the Guest's truth (revives props on round reset; a snapshot
  no newer than the one seen at the event never revives). `BreakableGuardrail`: same interface + mask.
- `FallOffZone`: `setup(cars, hulls, spawns, size, auth)`, `nearest_spawn(pos)`, `respawns`.

## Tests
- `tests/sim/test_[loopback_]train.gd`, `test_train_bot.gd` (T-058), `test_[loopback_]garage_door.gd` (T-033), `test_[loopback_]ice.gd`.
- `tests/sim/test_[loopback_]conveyor_belt.gd` (T-035), `tests/sim/test_[loopback_]car_lift.gd` (T-036/T-037), `test_water.gd`.
- `tests/sim/test_loopback_water.gd` (Guest prediction through water, 80 ms RTT profile).
- `tests/sim/test_loopback_blasts.gd` (Host prop chain + round reset and Bass Quake seen on the Guest).
- `tests/sim/test_desert_and_props.gd`, `tests/sim/test_loopback_props.gd` (T-015),
  `tests/sim/test_loopback_hay_bale.gd` (Etap A).
