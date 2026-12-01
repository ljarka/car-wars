# game/sim/weapons

## Scope
Plug-in Standard Weapon registry (`WeaponRegistry`), base weapon interface (`WeaponBase`),
authoritative projectile/mine simulation (`ProjectilePool`), Host/Guest visual projectile &
tracer renderer (`ProjectileView`), and per-arena combat coordinator (`CombatRig`).

## Files
- `weapon_base.gd` (`WeaponBase`) — abstract base for all Standard Weapons.
- `weapon_registry.gd` (`WeaponRegistry`) — stable `u8` weapon & projectile IDs, factory, labels.
- `autocannon.gd` (`AutoCannonWeapon`, `wpn:autocannon`) — hitscan twin gatling (`±15°`, `45 m`).
- `proximity_mine.gd` (`ProximityMineWeapon`, `wpn:mine`) — drops armed mine behind car.
- `projectile_pool.gd` (`ProjectilePool`) — authority mine timers, triggers, max-3 cap, snapshots.
- `projectile_view.gd` (`ProjectileView`) — Host/Guest `Mine_<id>` visuals + tracer beams.
- `combat_rig.gd` (`CombatRig`) — wires `DamageHull`, `WeaponLoadout`, pool, view, `PickupManager`.

## Public API
- `WeaponRegistry`: `NONE` (0), `AUTOCANNON` (1), `MINE` (2), `PROJ_MINE` (1);
  `standard_ids()`, `next_standard_id(cur)`, `create(id) -> WeaponBase`, `weapon_ref(id)`,
  `label_key(id)`, `mount_name(id)`.
- `ProjectilePool`: `setup(cars, hulls, authority := null)`, `teardown()`, `reset_round()`,
  `spawn_mine(owner_slot, pos) -> int`, `active_count(owner_slot := -1)`, `active_entries()`.
- `ProjectileView`: `setup(pool := null, authority := null)`, `teardown()`,
  `visual_node(proj_id) -> Node3D`, `visual_count() -> int`.
- `CombatRig`: `SANDBOX_PADS`, `hulls`, `loadouts`, `pool`, `view`, `pickups`,
  `setup(cars, meters, pad_specs, seed, authority := null)`, `teardown()`,
  `step_slot(slot, input, prev_input, sim_delta)`, `cycle_weapon(slot)`, `reset_round()`.

## Tests
- `tests/sim/test_base_weapons.gd`, `tests/sim/test_loopback_weapons.gd`.
