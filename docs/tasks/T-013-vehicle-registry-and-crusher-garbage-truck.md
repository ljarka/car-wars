# T-013 — `VehicleRegistry`, Golden Crate & **Crusher** Garbage Truck Compactor

- **Status:** queued (after T-012) — **completes `v0.2.0` Obtainium Playtest Milestone!**
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (§5 & §5.1), [ADR 0008](../decisions/0008-context-hygiene-and-plugin-registries.md), `game/sim/weapon_loadout.gd`, `game/sim/slow_mo_director.gd`
- **Touch ONLY:** `game/vehicles/vehicle_registry.gd`, `game/vehicles/crusher/`, `game/sim/specials/compactor_special.gd`, `game/sim/pickups/golden_special_crate.*`, `game/tests/test_crusher_compactor.gd`

## Goal
Create `VehicleRegistry`, the **Golden Special Crate**, and **Crusher (`veh:crusher`)** with its
**Hydraulic Compactor** Special exactly as specified in game-design §5.1.

## Requirements
1. `VehicleRegistry` + P1/P2 paint trim helper + `GoldenSpecialCrate` (first spawn `20 s`, respawn
   `18 s`, sets Slot 2 charges to max).
2. **`veh:crusher` (`garbage-truck.glb`):** `vehicles.crusher.*` stats from `TuningConfig`, front
   scoop jaws built from primitive meshes (animated), hazard strobes.
3. **`spc:compactor`:** front cone capture check (`compactor_range_m`, `±30°`, LOS) → whiff if no
   target; grab (kinematic attach) → crush (4 damage ticks, Heavy Impact slow-mo on first tick,
   **4 rhythmic hydraulic crunch haptic waves** via `HapticsDirector`) → eject
   (`compactor_eject_impulse`, `1.0 s` invulnerability). All fail-safes from §5.1 + a hard timeout.
4. **Fallback (roadmap Decision Gate):** if the grab is physically unstable on device, ship the
   simplified variant (victim frozen in place at the scoop, no Crusher driving during crush).
5. Headless `test_crusher_compactor.gd`: capture, whiff, crush damage, ejection, every fail-safe,
   and zero stuck state (victim never left frozen).

## Done when
- `./scripts/verify.sh` green; tag **`v0.2.0`** for the weapons & garbage-truck playtest.
