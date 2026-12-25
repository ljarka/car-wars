# game/tests

## Scope
Scene-based test runner, test tiers, fixtures and the windowed scene capture (ADR 0006, ADR 0007).
Never append tests to another task's file: each feature adds its own `test_*.gd` (ADR 0008).

## Files
- `runner/test_runner.tscn` + `.gd` — entry point; load check, tier discovery, budgets, exit code.
- `runner/load_checker.gd` (`LoadChecker`) — compiles every `.gd`, loads every `.tscn`/`.tres`,
  instantiates every scene; fails on errors **and warnings** (broken parent paths only warn).
- `runner/error_counter.gd` (`ErrorCounter`, an engine `Logger`) — counts engine errors in-process.
- `support/test_case.gd` (`TestCase`), `support/test_log.gd` (`TestLog`).
- `unit/` pure fast tests · `sim/` physics/scene tests (`--fixed-fps 60`) · `net_real/` real
  sockets, wall clock, each test ≤ 10 s · `smoke/` windowed renderer checks.
- `fixtures/*.gd.txt` / `*.tscn.txt` — deliberately broken inputs (invisible to import/export).
- `support/chassis_fixture.gd` (`ChassisFixture`) — ground/ramp/car builders for tests
  (`spawn_car(..., vehicle_id)`; a bare `crusher` gets a `CompactorBay`).
- `support/pack_fixture.gd` (`PackFixture`) — vehicle-pack folders/zips/catalog entries in
  `user://test_vehicle_packs/`; `support/tiny_http_server.gd` (`TinyHttpServer`, real sockets).
- `support/fake_nearby_transport.gd` — synchronous Nearby-like fake (weak peer ref) for gate tests.
- `capture/lobby_*_capture.tscn` — T-023 lobby states: setup/host_waiting/join_list/picking/
  optimizing/error/coop_arena/coop_lobby (`lobby_capture.gd` drives `WirelessLobby` with a loopback/fake peer).
- `capture/coop_{battle,spectator}_capture.tscn` — T-059 co-op fight and spectator view.
- `support/loopback_harness.gd` (`LoopbackHarness`) — in-process Host + Guest worlds; set
  `vehicle_ids` before `setup()` (T-013). The runner cancels slow-mo between tests (T-012).
- `capture/chassis_ramp_capture.tscn` — car on a ramp through the ChaseCamera (T-004b look).
- `capture/capture_scene.tscn` + `.gd` — used by `scripts/capture-scene.sh`;
  `capture/smoke_lit_cube.tscn` — reference lit scene for the capture/windowed smoke.
- `capture/crusher_damage.tscn` / `crusher_wreck.tscn` — rear views at damage stages 3 and 4.

## Public API
- Test file: `extends TestCase`, methods `test_*` (may `await`); optional `before_each()` /
  `after_each()`; set `tick_budget` (frames, default 600) in `before_each()` for long sim tests.
- Asserts: `assert_true/false(cond, msg)`, `assert_eq(actual, expected, msg)` (type-strict),
  `assert_near(a, b, tol, msg)`, `fail(msg)`; waits: `await await_physics_frames(n)`,
  `await await_process_frames(n)`.
- Provoked errors: `TestLog.expect_errors_begin()` … `TestLog.expect_errors_end(n)` (exact count;
  stderr markers make `verify.sh` ignore those lines). Any other engine error fails the test.
- `LoadChecker.check_script(path)`, `check_script_source(src)`, `check_resource(path)` → `""` or
  a failure message.
- Run: `godot --headless --path game --fixed-fps 60 res://tests/runner/test_runner.tscn --
  [--unit] [--sim] [--net-real] [--smoke] [--skip-load] [--filter=<substr>]`.
  Last line `CARWARS_RUNNER_DONE failures=N`; exit code 1 on any failure.
- After each test the runner restores `Engine.time_scale = 1.0` and `paused = false`.
- `RealClock` virtual mode under `--fixed-fps` is wired here when `RealClock` exists (T-004a).

## Tests
- `unit/test_runner_self_check.gd` — broken fixtures are detected; error markers count exactly.
- `unit/test_smoke.gd` — Jolt, 60 ticks, interpolation, layer names, strict typing, en/pl.
- `sim/test_engine_time_scale.gd` — ADR 0002 spike: 60 ticks/60 frames, `step = 0.25/60`,
  equal fall in sim time (measured 0.62 % apart on 4.6.3, limit 1 %).
- `unit/test_tuning_*.gd`, `unit/test_throttle.gd`, `unit/test_clocks.gd`, `unit/test_android_bridge.gd`.
- `sim/test_chassis.gd`, `sim/test_chassis_modes.gd` — chassis (T-004b).
- `unit/test_input_controls.gd`, `unit/test_haptics.gd`, `sim/test_tilt_steering.gd` — controls (T-005).
- `smoke/test_windowed_renderer.gd` — `mobile` renderer, non-blank viewport (windowed only).
