# T-012 — Remaining 3 Vehicles & Specials (*Interceptor*, *Bruiser*, *Viper*)

- **Status:** queued (after T-011)
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (Section 4), `game/vehicles/vehicle_registry.gd`, `game/vehicles/crusher/`
- **Touch ONLY:** `game/vehicles/interceptor/`, `game/vehicles/bruiser/`, `game/vehicles/viper/`, `game/sim/specials/`, `game/vehicles/vehicle_registry.gd`, `game/tests/test_roster_specials.gd`

## Goal
Add the remaining 3 *Vigilante 8*-style vehicles and their signature **Specials** as isolated
plug-ins in `VehicleRegistry`, reading stats from `TuningConfig`.

## Requirements
1. **`veh:interceptor` + `spc:twin_plasma`:** Muscle coupe + twin-beam plasma barrage (`2` charges).
2. **`veh:bruiser` + `spc:bass_quake`:** Monster off-road pickup + seismic ground shockwave (`bass_quake_radius_m`, skyward launch + Heavy Impact Slow-Mo).
3. **`veh:viper` + `spc:swarm_storm`:** Agile combat buggy + **6 vertical-launch homing micro-missiles** raining down from the sky.
4. Headless `test_roster_specials.gd` verifying all 4 vehicles spawn cleanly with P1/P2 trims and each Special deals expected damage/impulse.

## Done when
- `./scripts/verify.sh --quick` green; every `.gd` ≤ `300` lines and `.tscn` ≤ `250` lines.
