# T-013 — `VehicleRegistry`, Golden Crate & **Crusher** Garbage Truck Compactor

- **Status:** queued (after T-012) — **completes `v0.2.0` Obtainium Playtest Milestone!**
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (§5 & §5.1), [specs/networking.md](../../specs/networking.md) §3.5, [ADR 0008](../decisions/0008-context-hygiene-and-plugin-registries.md), [ADR 0015](../decisions/0015-authority-and-sim-events-from-day-one.md), `game/sim/AGENTS.md`, `game/vehicles/AGENTS.md`
- **Touch ONLY:** `game/vehicles/vehicle_registry.gd`, `game/vehicles/paint_trim.gd`, `game/vehicles/crusher/`, `game/sim/specials/compactor_special.gd`, `game/sim/specials/compactor_grab.gd`, `game/sim/pickups/golden_special_crate.*`, `game/arenas/sandbox/` (golden pad + vehicle select), `game/tests/sim/test_crusher_compactor.gd`, `game/tests/sim/test_net_loopback.gd` (append), shared files

## Goal
`VehicleRegistry`, the **Golden Special Crate**, and **Crusher (`veh:crusher`)** with its
**Hydraulic Compactor** exactly as specified in game-design §5.1 — physically safe and 2P-ready.

## Requirements
1. `VehicleRegistry` (id → scene, stats prefix, Special id) + P1/P2 paint trim + `GoldenSpecialCrate`
   (first spawn `20 s`, respawn `18 s`, sets Slot 2 charges to max; registers `REFILL SPECIAL` via
   `Tuning.register_sandbox_action(...)`).
2. **`veh:crusher`** (Kenney garbage truck, ≤ 250-line `.tscn`): `vehicles.crusher.*` stats, front
   scoop jaws from primitive meshes (jaw animations in a separate `.tres` so `.tscn` stays well under
   250 lines), hazard strobes.
3. **`spc:compactor`** (state machine in `compactor_grab.gd`, all phases on `SimClock`):
   capture check (`compactor_range_m`, `±30°`, LOS; lag-compensated tolerance in 2P) → `whiff`
   (short cooldown, charge kept); grab (`FREEZE_MODE_KINEMATIC`, chassis + auto-righting + fall-off
   disabled, two-way collision exception, `tween_method` interpolating `t ∈ [0..1]` against live
   `CompactorBay.global_transform` in `TWEEN_PROCESS_PHYSICS`) → crush (4 damage ticks, Heavy Impact
   slow-mo on the first, **4 rhythmic crunch haptic waves**) → eject (`ShapeCast3D` free-spot check
   + fallbacks, zero `linear_velocity`/`angular_velocity`, unfreeze, `reset_physics_interpolation()`,
   `compactor_eject_impulse`, `1.0 s` invulnerability, exception removed after `0.5 s`). Every phase
   emits `compactor_grab`. All §5.1 fail-safes + `compactor_timeout_ms`.
4. **Fallback (roadmap Decision Gate):** if the grab is unstable on device, the simplified variant
   (victim frozen in place at the scoop, no Crusher driving during crush) behind one tuning bool.
5. Tests: capture, whiff, crush damage, ejection into a blocked spot, every fail-safe, zero stuck
   state (victim never left frozen or collision-exempt); loopback — Guest as victim freezes/unfreezes
   strictly from snapshot `status_flags` bit 5 (`grabbed_in_compactor`); Guest as Crusher renders
   the victim at its local `CompactorBay` and blends smoothly on `eject`.

## Done when
- `./scripts/verify.sh` green; tag **`v0.2.0`** for the weapons & garbage-truck playtest (vs. the
  sandbox target car).
