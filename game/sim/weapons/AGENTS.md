# game/sim/weapons

## Scope
Plug-in Standard Weapon registry (`WeaponRegistry`), base weapon interface (`WeaponBase`),
authoritative pooled projectiles (`ProjectilePool`: mines, shells, missiles, rockets as swept
queries), Host/Guest projectile & tracer renderer (`ProjectileView`) and the per-arena combat
coordinator (`CombatRig`). Specs: game-design §2.3, §6.1; networking §3 (projectile cap/priority).

## Files
- `weapon_base.gd` (`WeaponBase`) — interface + shared `guided_step` (seeker, swept hit) + `load_pod`.
- Pods: generated `assets/generated/weapons/<pod>.glb` (`tools/assets/weapons`), base plate on the
  mount marker (`LeftMount`: gatling; `RightMount`: machine gun; `HoodMount`: salvo; `RoofMount`:
  missile; `TrunkMount`: mortar, mines). Each
  weapon's `MUZZLE` const (mount space) is the shot origin — update it when a pod model changes.
- `weapon_registry.gd` (`WeaponRegistry`) — stable `u8` weapon & projectile ids, factory, labels.
- `autocannon.gd` (`wpn:autocannon`, hitscan gatling), `proximity_mine.gd` (`wpn:mine`) — T-010;
  `machine_gun.gd` (`wpn:machine_gun`, hitscan) — weapon look pass. Both use `hitscan_fire`.
- Dropped mines render `assets/generated/weapons/landmine.glb` (olive, red fuze dot) in `ProjectileView`.
- `pod_spinner.gd` (`PodSpinner`) — spins a pod's `spin` node on its own `weapon_fired` events.
- `sky_mortar.gd` (`wpn:sky_mortar`, lead + scatter via `MortarMath`, ring via `target_pos`),
  `homing_missile.gd` (`wpn:homing_missile`, sticky `±45°` lock), `rocket_salvo.gd`
  (`wpn:rocket_salvo`, 3 micro-homing rockets) — T-011.
- `projectile_pool.gd` (`ProjectilePool`), `projectile_view.gd` (`ProjectileView`),
  `combat_rig.gd` (`CombatRig`: hulls, loadouts, pool, view, `OrdnanceFx`, pickups; T-012
  `damage_vfx` per car, `explosions` pool, one `VfxPrewarm`; teardown cancels slow-mo; T-013
  `specials` per car from `VehicleRegistry`, Slot 2 charges per car, `set_spawn_points()`).

## Public API
- `WeaponRegistry`: `NONE` 0, `AUTOCANNON` 1, `MINE` 2, `SKY_MORTAR` 3, `HOMING_MISSILE` 4,
  `ROCKET_SALVO` 5, `MACHINE_GUN` 6 (`DEFAULT_WEAPON`, infinite); `PROJ_MINE` 1..`PROJ_ROCKET` 4;
  `standard_ids()`, `crate_ids()`, `is_infinite(id)`, `next_standard_id(cur)`, `create(id)`,
  `weapon_ref(id)`, `label_key(id)`, `mount_name(id)`, `is_hitscan(id)`, `weapon_for_projectile(type)`, `projectile_priority(type)`.
- `WeaponBase`: `try_fire(ctx)` (ctx: `slot`, `car`, `target_car`, `target_hull`, `target_slot`,
  `pool`, `authority`, `enemies` car -> hull), `step_projectile(entry, delta, pool) -> bool` (true = finished),
  `build_pod_mesh()`; static `mount_origin(car, mount, muzzle)`, `load_pod(name, glb)`; `hitscan_fire(ctx, mount,
  muzzle, dmg)`. `PodSpinner`: `setup(authority, slot, weapon_id)`, `spin_rps`. Subclasses
  must not use their own `class_name` (see net/AGENTS.md gotcha).
- `ProjectilePool`: `rng` (match seed), `setup(cars, hulls, authority, match_seed)`, `spawn_mine`,
  `spawn(type, owner, pos, vel, extra) -> int`, `active_count`, `active_entries`, `car(slot)`,
  `is_alive(slot)`, `is_locked_on(slot)`, `aim_target(slot)`, `nearest_enemy(slot, current)` (`Teams`), `sweep(from, to, owner)`, `hit_car`, `blast(..., owner)` (spares allies),
  `detonate(entry, pos)` (emits `projectile_exploded`). Writer: priority-capped projectiles +
  `MISSILE_LOCKED_WARNING` flags.
- `ProjectileView`: `setup(pool, authority)`, `visual_node(proj_id)`, `visual_count()`; Guest
  renders the interpolated playout (same timeline as delayed blasts).
- `CombatRig`: `SANDBOX_PADS`, `hulls`, `loadouts`, `pool`, `view`, `fx`, `pickups`,
  `setup(cars, meters, pad_specs, seed, authority)`, `step_slot(...)`, `cycle_weapon(slot)`, `reset_round()`.

## Tests
- `tests/sim/test_base_weapons.gd`, `tests/sim/test_loopback_weapons.gd` (T-010);
  `tests/unit/test_mortar_math.gd`, `tests/sim/test_guided_weapons.gd`,
  `tests/sim/test_loopback_guided.gd` (T-011); `test_loopback_weapon_pods.gd` (MG + gatling, Guest). Capture: `res://tests/capture/mortar_capture.tscn`,
  `res://tests/capture/weapon_pods_capture.tscn` (all pods on cars; `CW_POD_VIEW=side|close|front`),
  `pod_drive_capture.tscn` (sandbox: equip + drive / drop mines; env vars in the file header).
