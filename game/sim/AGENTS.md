# game/sim

## Scope
Authoritative simulation: `Authority` (+ snapshot hooks), `HapticsDirector`, audio,
`SlowMoDirector`, chase camera. Sub-folders have their own `AGENTS.md` (ADR 0008 item 6).
Physics rules: ADR 0002 (time-scale safety, collision layers, control modes).

## Files
- `chase_camera.gd` (`ChaseCamera`) — chase rig, see Public API.
- Sub-folders: `chassis/` (raycast car physics — read `chassis/AGENTS.md`); later `weapons/`,
  `specials/`, `pickups/`, `props/`, `vfx/`, `match/`, `bot/`.

## Public API
- `ChaseCamera` (`Node3D`): `target` (Node3D; a `ChassisPhysics` enables the Boost FOV kick),
  `add_trauma(amount 0..1)`, `snap()`, `camera` (`Camera3D` child, made current). Follows the
  target's interpolated transform; physics interpolation OFF; collision ray (mask `world`,
  excluding the car) + smoothing in `_process` with **unscaled** delta (real-time during
  slow-mo). Live `camera.*` tuning.
- Chassis: see `chassis/AGENTS.md`.

## Tests
- `tests/sim/` (+ `test_loopback_<feature>.gd` per feature, ADR 0015). Camera is exercised by
  `tests/capture/chassis_ramp_capture.tscn` (look at it with `capture-scene.sh`).
