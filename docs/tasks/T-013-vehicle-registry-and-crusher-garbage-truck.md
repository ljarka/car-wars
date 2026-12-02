# T-013 — `VehicleRegistry`, Golden Crate & **Crusher** Garbage Truck Compactor

- **Status:** done (2026-12-02) — ready to tag `v0.2.0`; `waiting for owner:` phone Crusher check — **completes `v0.2.0` Obtainium Playtest Milestone!**
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (§5 & §5.1), [specs/networking.md](../../specs/networking.md) §3.5, [ADR 0008](../decisions/0008-context-hygiene-and-plugin-registries.md), [ADR 0015](../decisions/0015-authority-and-sim-events-from-day-one.md), `game/sim/AGENTS.md`, `game/vehicles/AGENTS.md`
- **Touch ONLY:** `game/vehicles/vehicle_registry.gd`, `game/vehicles/paint_trim.gd`, `game/vehicles/crusher/`, `game/sim/specials/compactor_special.gd`, `game/sim/specials/compactor_grab.gd`, `game/sim/pickups/golden_special_crate.*`, `game/arenas/sandbox/` (golden pad + vehicle select), `game/tests/sim/test_crusher_compactor.gd`, `game/tests/sim/test_loopback_compactor.gd`, shared files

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
   `compactor_eject_impulse` via `apply_external_impulse`, `1.0 s` invulnerability, exception
   removed after `0.5 s`). Every phase emits `compactor_grab`. All §5.1 fail-safes +
   `compactor_timeout_ms`, incl. **victim KO mid-crush** (release at the bay, then wreck) and
   **Crusher falling with a victim** (victim respawned without fall damage). The victim is a
   `PUPPET` chassis; lag-compensated capture uses `Authority.rewound_position`.
   **Guest view:** snapshot flags bit 5 (victim) and bit 8 (`compactor_active`, Crusher drive
   scale); the reader attaches a flagged victim to the locally shown Crusher's `CompactorBay`
   (networking §3.5, symmetric rule).
4. **Fallback (roadmap Decision Gate):** if the grab is unstable on device, the simplified variant
   (victim frozen in place at the scoop, no Crusher driving during crush) behind one tuning bool.
5. Tests: capture, whiff, crush damage, ejection into a blocked spot, every fail-safe, zero stuck
   state (victim never left frozen or collision-exempt); `test_loopback_compactor.gd` — Guest as victim
   becomes `PUPPET` strictly from snapshot `status_flags` bit 5, stays attached to the shown
   Crusher (gap `< 0.3 m`) and re-converges `< 300 ms` after eject; Guest as Crusher predicts the
   reduced drive speed (bit 8), renders the victim at its local `CompactorBay` and blends smoothly
   on `eject`. Capture the Crusher and a mid-crush frame with `capture-scene.sh`; inspect.

## Done when
- `./scripts/verify.sh` green; report **ready to tag `v0.2.0`** for the weapons & garbage-truck
  playtest (vs. the sandbox target car; owner tags).
