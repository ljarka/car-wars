# T-011 — `VehicleRegistry`, Golden Crate & **Crusher** Garbage Truck Compactor

- **Status:** queued (after T-010) — **completes `v0.2.0` Obtainium Playtest Milestone!**
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (Section 4), [ADR 0008](../decisions/0008-context-hygiene-and-plugin-registries.md), `game/sim/weapon_loadout.gd`, `game/sim/slow_mo_director.gd`
- **Touch ONLY:** `game/vehicles/vehicle_registry.gd`, `game/vehicles/crusher/`, `game/sim/specials/compactor_special.gd`, `game/sim/pickups/golden_special_crate.*`, `game/tests/test_crusher_compactor.gd`

## Goal
Create `VehicleRegistry`, the **Golden Special Crate**, and **Crusher (`veh:crusher` — Armored
Garbage Truck)** with its **Hydraulic Compactor** Special that crushes enemy cars inside its bay in
*Burnout* slow-mo!

## Requirements
1. `VehicleRegistry` + P1/P2 paint trim helper + `GoldenSpecialCrate` (`18 s` respawn, loads Slot 2).
2. **`veh:crusher` (`garbage-truck.glb`):** `vehicles.crusher.*` stats from `TuningConfig`, animated rear/front compactor scoop jaws, hazard strobes.
3. **`spc:compactor`:** `compactor_range_m` suction cone pulls enemy into the bay, crushes for `compactor_crush_ms` in Slow-Mo with sparks, grinding jaws & **4 rhythmic hydraulic crunch haptic waves** (`HapticsDirector`), then blasts the car out with `compactor_eject_impulse` (with strict timeout safety guard).
4. Headless `test_crusher_compactor.gd` verifying capture, crush damage, ejection, and zero stuck state.

## Done when
- `./scripts/verify.sh` green; ready to tag **`v0.2.0`** for **Obtainium** weapon & Garbage Truck playtest!
