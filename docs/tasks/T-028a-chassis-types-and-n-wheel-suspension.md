# T-028a — Chassis type registry & N-wheel suspension (no behaviour change)

- **Status:** queued (after T-027a)
- **Read first (context budget):** [ADR 0002](../decisions/0002-arcade-raycast-rigidbody-physics.md), [ADR 0023](../decisions/0023-vehicle-packs-and-chassis-types.md) item 7, `game/sim/chassis/AGENTS.md`, `game/vehicles/AGENTS.md`, `game/core/AGENTS.md` (`CarState`)
- **Touch ONLY:** `game/sim/chassis/`, `game/vehicles/pack/pack_manifest.gd` (+ shared files: tuning JSONs, `game/tests/`)

## Goal
Prepare the chassis for other vehicle kinds without changing how any car drives today:
suspension over a wheel list instead of 4 fixed corners, and a named chassis type that selects
the drive model (only `car` exists after this task).

## Requirements
1. **Wheel list:** `Suspension` builds its rays from a wheel layout (positions from
   `wheel_half_track_m` / `wheel_half_base_m` + `axle_count`, default 2 = today's 4 corners);
   `grounded / 4.0` in `chassis_physics.gd` becomes `grounded / wheel_count`.
   `grounded_corners()` keeps its meaning for 4-wheel cars.
2. **`axle_count`** (2 or 3) for packs comes from the manifest physics (overlay, ADR 0023
   item 3); roster cars keep 2 without a new schema key, so `sim_schema_hash` is unchanged.
3. **Chassis types:** `ChassisTypes.create(type) -> {suspension, drive}`; `ChassisPhysics`
   gets `chassis_type` (default `car`); the manifest accepts only registered types.
4. **No behaviour change:** `test_chassis.gd`, `test_chassis_modes.gd` (flat 0.09 m / ramp
   1.8 % time-scale tolerance), `test_water.gd` and every loopback test pass unchanged.
5. **Tests:** a 6-wheel (3-axle) fixture pack drives straight, climbs the ramp and passes the
   time-scale 1.0 vs 0.25 check; unit test for the wheel layout.

## Done when
- Size caps: `chassis_physics.gd` is at 276 lines — the type registry goes in its own file.
- `./scripts/verify.sh` green with no golden value changed; capture of the 6-wheel fixture in
  the sandbox (ray debug visible) inspected.
