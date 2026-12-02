# game/sim/props

## Scope
Static arena hazards and props with gameplay effect (specs/game-design.md §7.1). Barrels and
guardrails arrive in T-015; shallow water since ADR 0017.

## Files
- `water_zone.gd` (`WaterZone`) — `Area3D` (layer `hazards`, mask `vehicles`) that calls
  `ChassisPhysics.set_in_water(true/false)` on enter/exit. Prefab: `arenas/prefabs/water_pool.tscn`
  (cylinder r 5.4 m + `farm_kit/pond.glb`).
- `destructible_prop.gd` (`DestructibleProp`) — tactical `"fuel_barrel"` and `"gas_pump"` props:
  hitscan/projectile/ram damage, blast + impulse, staggered chain explosions, hidden pickup reveal
  (`weapons.barrel_*` / `pump_*` / `prop_*` / `blast_*`, `sim`). `prop_visual.gd` (`PropVisual`) — meshes.

## Public API
- `WaterZone.cars_inside() -> int`. Effect lives in the chassis (`driving.water_speed_mult`,
  `driving.water_grip_mult`, `driving.water_drag`, all `sim`). Static geometry: Host and Guest
  derive the same wet state, nothing is replicated (ADR 0017).
- `DestructibleProp`: `setup(kind, index, pos, cars, hulls, explosions, auth, reveal_pad)`, `teardown()`,
  `reset_round()`, `apply_prop_damage(amount, source)` / `trigger_chain(delay_s)` (authority only),
  `destroyed`, `is_presented_destroyed()`, static `blast_falloff(...)`, `blast_velocity(diff, mag)`.
  Event `prop_destroyed` (`prop_id` = index, `kind`, `pos`) drives the blast on every peer; snapshot
  `intact_props_mask` bit `prop_index` is the Guest's truth (revives props on round reset).

## Tests
- `tests/sim/test_water.gd` (slows > 20 %, capped top speed, recovery, zone bookkeeping).
- `tests/sim/test_loopback_water.gd` (Guest prediction through water, 80 ms RTT profile).
- `tests/sim/test_loopback_blasts.gd` (Host prop chain + round reset and Bass Quake seen on the Guest).
