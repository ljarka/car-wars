# game/arenas

## Scope
Prefabs, sandbox, `arena_builder.gd`, `ArenaRegistry`, one folder per arena with
`layout.json` + small `<id>.tscn` (ADR 0008 item 2; `check-boundaries.sh` requires the JSON in
every arena folder except `prefabs/`).

## Files
- `prefabs/` — `ramp.tscn` (low edge at origin, rises 2.5 m over 10 m along -Z, 8 m wide),
  `wall.tscn` (40 x 3 x 1 m), `pillar.tscn` (r 1.2 m, 5 m), `crate_pad.tscn` (visual pad +
  `CrateSpawn` marker, no collision yet). Primitive meshes + shapes, layer `world`.
- `sandbox/` — `sandbox.tscn` + `sandbox.gd` (`Sandbox`, `arena:sandbox`, main scene),
  `layout.json` (spawns by slot), `sandbox_pause.tscn/.gd` (`PAUSE` / `DBG` buttons + panel),
  `local_input_driver.gd` (`LocalInputDriver`).

## Public API
- `Sandbox`: `REF_ID`, `PLAYER_SLOT` (0), `TARGET_SLOT` (1), `spawn_points` (Array[Transform3D]),
  `get_car(slot) -> ChassisPhysics`, `set_car_driver(slot, driver)` / `get_driver(slot)` — a
  driver is any object with `next_input(car, sim_delta) -> PlayerInput` (`LocalInputDriver`,
  `DummyDriver`, later bot / net); `null` = no input. `boost_meter(slot)` (sandbox owns one
  `BoostMeter` per slot, emits `boost_activated` / `boost_denied`), `controller`, `camera`,
  `reset_cars()`, `set_paused(on)`. Android back toggles Pause; orientation locked while driving.
- Tilt neutral: auto-captured once the grip is plausible (|roll| <= `controls.gyro_max_tilt_deg`)
  and held within the deadzone for `controls.auto_center_settle_ms`; Pause -> Re-center.

## Tests
- `tests/sim/test_sandbox.gd` (loads, 10 s drive, dummy circle, driver swap, auto-neutral).
- Look: `./scripts/capture-scene.sh res://arenas/sandbox/sandbox.tscn sb.png --frames 180`.
