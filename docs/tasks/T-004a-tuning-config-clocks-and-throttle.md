# T-004a — `TuningConfig`, Clocks (`SimClock`/`RealClock`), `ThrottleStateMachine` & `BoostMeter`

- **Status:** done (2026-11-30)
- **Read first (context budget):** [docs/tuning-panel.md](../tuning-panel.md) §1 & §4, [ADR 0006](../decisions/0006-headless-verify-and-subsystem-boundaries.md), [ADR 0009](../decisions/0009-live-tuning-panel-and-json-patch.md), [specs/game-design.md](../../specs/game-design.md) (§2.2, §3), `game/core/AGENTS.md`
- **Touch ONLY:** `game/config/` (`default_tuning.json`, `tuning_schema.json`, `tuning.gd`), `game/core/tuning_config.gd`, `game/core/sim_clock.gd`, `game/core/real_clock.gd` (one `class_name` per file), `game/core/tuning_schema.gd` (split from `tuning_config.gd` for the 300-line cap), `game/core/throttle_state_machine.gd`, `game/core/boost_meter.gd`, `game/core/player_input.gd`, `game/core/car_state.gd`, `game/tests/runner/test_runner.gd` (virtual `RealClock` hook), `game/tests/unit/test_tuning_config.gd`, `game/tests/unit/test_throttle.gd`, `game/tests/unit/test_clocks.gd`, `game/tests/unit/test_tuning_autoload.gd`, shared files

## Goal
Build the pure data-driven tuning foundation, explicit simulation vs. real clocks (with deterministic
virtual `RealClock` stepping for `--fixed-fps 60` tests), and the throttle/boost state machines —
every constant driven by `TuningConfig`.

## Requirements
1. `tuning_schema.json` + `default_tuning.json` (categories & scopes per ADR 0009) + `TuningConfig`
   (`RefCounted`: load, validate, coerce types, **quantize numbers to `step`**, sanitize overrides
   on load (unknown/wrong-type dropped, clamped, equal-to-default removed), JSON written with
   `full_precision`, `sim_config_hash()` of the effective `sim` config, overrides at `user://tuning_overrides.json`,
   `export_diff_json()`, `import_patch_json()` with all-or-nothing validation, `reset_tab()`,
   `reset_all()`, `sim_schema_hash()`, `sim_defaults_hash()` with explicit fixed-precision float
   formatting, `session_config(host_diff)`, `restore_local_overrides()`) + `Tuning` autoload
   emitting `tuning_changed(key, value)` (debounced save on `RealClock`) and exposing
   `register_sandbox_action(id, callable)` for T-007b/T-010/T-013.
2. `clocks.gd`: `SimClock` (accumulates `_physics_process(delta)`) and `RealClock`
   (`Time.get_ticks_msec()` in production, virtual per-frame `+1000.0 / 60.0 ms` stepping when
   enabled by `test_runner.gd` under `--fixed-fps 60`).
3. `ThrottleStateMachine` (`REVERSE / STOP / DRIVE`, auto-throttle in `DRIVE`, Swipe Down rule with
   `2.0 m/s`) + `BoostMeter` (`0..100`, start `50`, cost, recharge, drift bonus, duration on
   `SimClock`) as a separate class so the Host owns it in 2P (ADR 0012).
4. Shared structs used by the chassis (T-004b), input (T-005), bot and net: `PlayerInput`
   (`RefCounted`: steer, throttle state, fire held, boost/special counters) and `CarState`
   (position, rotation, linear + angular velocity).
5. Initial keys include `vehicles.prototype.*`, `controls.tilt_enabled`, `controls.debug_gestures`.
6. Tests: schema ↔ defaults consistency, type coercion, step quantization + exact JSON round trip,
   override sanitizing, diff/import/reset, canonical hash stability,
   session config + local override restore, virtual `RealClock` stepping, throttle transitions,
   boost meter.

## Done when
- `./scripts/verify.sh --quick` green (`≤ 300` lines per `.gd`); `game/config/AGENTS.md` and
  `game/core/AGENTS.md` list the new Public API.

## Hand-off notes (2026-11-30)
- Emulator (API 37): app starts with the `Tuning` autoload, JSONs ship in the APK, no errors.
- Quantization rounds to the step's decimals after `lo + k * step` (`0 + 20 * 0.1` would be
  `2.0000000000000004`); JSON round trip is bit-exact (tested).
- `OS.get_cmdline_args()` does not contain `--fixed-fps`: the runner makes `RealClock` virtual in
  every tier except `--net-real` (the only tier `verify.sh` runs without `--fixed-fps`).
- Boost keeps recharging while active (spec is silent; tune later). `BoostMeter` ends the boost
  with a `1e-9 s` epsilon (summed `1/60` steps are not exact).
- Broken override files are parsed with `JSON.new().parse()` (no engine error; reported in
  `last_errors` and printed as `[ERR] tuning …`).
