# T-014 — Remaining 3 Vehicles & Specials (*Interceptor*, *Bruiser*, *Viper*)

- **Status:** queued (after T-013)
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (§5), `game/vehicles/vehicle_registry.gd`, `game/vehicles/crusher/`
- **Touch ONLY:** `game/vehicles/interceptor/`, `game/vehicles/bruiser/`, `game/vehicles/viper/`, `game/sim/specials/`, `game/vehicles/vehicle_registry.gd`, `game/tests/test_roster_specials.gd`

## Goal
Add the remaining 3 vehicles and their Specials as isolated plug-ins in `VehicleRegistry`.
(Cut-line item: Viper may be dropped if behind schedule — roadmap.)

## Requirements
1. **`veh:interceptor` + `spc:twin_plasma`:** 2 charges, twin-beam volley with `±15°` aim-assist,
   blue-white blast + strong backward knockback (no shields mechanic).
2. **`veh:bruiser` + `spc:bass_quake`:** 2 charges, `bass_quake_radius_m` ring with full damage inside
   `6 m` and falloff, launches cars & barrels `bass_quake_up_impulse`.
3. **`veh:viper` + `spc:swarm_storm`:** 1 salvo of 6 vertical-launch micro-missiles that home from above.
4. Each Special requests Heavy Impact slow-mo once per activation on hit.
5. Headless `test_roster_specials.gd`: all 4 vehicles spawn with P1/P2 trims; each Special's max
   damage stays within `35–70%` of the lightest car's HP (balance guard).

## Done when
- `./scripts/verify.sh --quick` green; every `.gd` ≤ 300 lines and `.tscn` ≤ 250 lines.
