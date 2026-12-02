# game/sim/specials

## Scope
Vehicle Specials (Slot 2, game-design §5): authority logic, sim-time phases, `sim_event`s and
snapshot flags; presentation lives with the car (`vehicles/<id>/`). T-013: Crusher's
`spc:compactor`; T-014 adds `spc:twin_plasma`, `spc:bass_quake`, `spc:swarm_storm`.

## Files
- `compactor_special.gd` (`CompactorSpecial`) — activation, capture check (cone, LOS, 2P rewind),
  whiff cooldown (charge kept), snapshot bit 5 / 8 writer, Guest attach reader + release blends.
- `compactor_grab.gd` (`CompactorGrab`) — GRAB / CRUSH / eject state machine, fail-safes,
  collision exceptions, eject spot query, simple fallback (`weapons.compactor_simple`).
- `bass_quake_special.gd` (`BassQuakeSpecial`, `spc:bass_quake`) — Bruiser 360° sonic shockwave:
  full damage inside `bass_quake_full_radius_m`, falloff to `bass_quake_min_falloff` at the edge,
  launch, props via the `destructible_props` contract (`sim/AGENTS.md`); rings from `special_fired`.
- `swarm_storm_special.gd` (`SwarmStormSpecial`, `spc:swarm_storm`) — Viper 6 pooled `PROJ_ROCKET`s
  (`swarm_storm_damage` each, locked inside `±swarm_storm_lock_deg`, source `spc:swarm_storm`).
- `twin_plasma_special.gd` (`TwinPlasmaSpecial`, `spc:twin_plasma`) — Interceptor twin cyan beams
  (`weapons.twin_plasma_*`); damage on the authority, beams on every peer from `special_fired`.
- Every Special requests Heavy Impact slow-mo (`SlowMoDirector.IMPACT`) once per activation that hits.
- `star_cannon_special.gd` (`StarCannonSpecial`, `spc:star_cannon`) — Prototype heavy hood cannon firing a spinning 3D glowing star projectile.

## Public API
- `CompactorSpecial`: `REF_ID`, `grab`, `setup(crusher, slot, cars, hulls, authority)`,
  `teardown()`, `try_activate() -> bool` (true = grabbed, spend the charge), `cancel(why)`,
  `is_busy()`, `whiff_left_s()`, `attached_slot()` (Guest). Created by `CombatRig` from
  `VehicleRegistry.special_id`; `CombatRig._trigger_special` spends charges.
- `CompactorGrab`: `State`, `state`, `victim_slot`, `spawn_provider` (`Callable(slot, near) ->
  Transform3D`), `start(victim, slot, hull)`, `cancel(why)`, `is_busy()`, `bay_transform()`,
  `hold_exception(body, seconds)`, `clear_exceptions()`. Victim damage lock via
  `DamageHull.exclusive_source = "compactor"`.
- Event `compactor_grab` (`crusher_slot`, `victim_slot`, `phase` grab|crush|tick|eject|cancel|
  whiff|release, `eject_vel`): VFX / SFX / haptics only (`HapticsDirector` `compactor_crunch`).
- Event `special_fired` (`player_slot`, `special` = `REF_ID`, `pos`): one-shot Special presentation.

## Tests
- `tests/sim/test_roster_specials.gd` (trims, balance guard 35–70 % of the lightest HP, props
  contract), `tests/sim/test_loopback_specials.gd` (Guest view, re-convergence) — T-014; look:
  `tests/capture/roster_specials_capture.tscn` (3 Specials mid-effect, P1 / P2 trims, P2 damaged).
- `tests/sim/test_crusher_compactor.gd`, `tests/sim/test_loopback_compactor.gd`,
  `tests/sim/test_loopback_blasts.gd` (Bass Quake); look:
  `tests/capture/crusher_{still,crush,sandbox}.tscn`.
