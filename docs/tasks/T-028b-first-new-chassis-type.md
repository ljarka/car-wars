# T-028b — First new chassis type (hover / tank / motorbike — owner picks one)

- **Status:** queued (after T-028a); waiting for owner: which type first
- **Read first (context budget):** [ADR 0002](../decisions/0002-arcade-raycast-rigidbody-physics.md), [ADR 0023](../decisions/0023-vehicle-packs-and-chassis-types.md) item 7, `game/sim/chassis/AGENTS.md`, `game/core/AGENTS.md` (`CarState`, snapshot), [specs/game-design.md](../../specs/game-design.md) (vehicles)
- **Touch ONLY:** `game/sim/chassis/` (new drive model + type registration), `game/vehicles/pack/` (manifest fields) (+ shared files: tuning JSONs, `snapshot_state.gd` / `net_codec*.gd` only if new state is needed, `game/tests/`)

## Goal
Add one new built-in chassis type that packs can select with `"chassis": "<type>"`, proving
the ADR 0023 path for different physics. Candidates (owner picks; the others get their own task):
- **hover:** no wheel grip, hovers over ground and water, slides; least new network state.
- **tank:** differential steering (turn in place), high grip, slow; turret is out of scope.
- **motorbike:** 2 wheels, lean into turns, balance / auto-righting rework; most new state.

## Requirements
1. New drive model + suspension variant registered in `ChassisTypes`; all its numbers are
   `sim` tuning keys `driving.<type>.*` (+ schema), per-pack values via the manifest overlay.
2. Respects ADR 0002: forces/torques only, `delta = time_scale / 60`, chassis API only
   (`queue_correction`, `apply_external_impulse`, `PUPPET`), auto-righting works for the type.
3. Prediction / correction / PUPPET work unchanged; if the type needs extra state (e.g. lean
   angle) it is added to `CarState` + snapshot + codec with writer and reader.
4. Weapons, rams, Specials, water and slow-mo work on the new type (they use the chassis API).
5. **Tests:** `test_chassis_<type>.gd` (accel, turn, ramp, auto-right), time-scale 1.0 vs 0.25,
   `tests/sim/test_loopback_chassis_<type>.gd` (Guest node follows the Host); a fixture pack.

## Done when
- `./scripts/verify.sh` green; capture of the new type in the sandbox inspected;
  `waiting for owner`: phone feel check of the new type in solo and 2P.
