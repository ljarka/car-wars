# game/config

## Scope
Gameplay tuning data + the `Tuning` autoload (ADR 0009). Every gameplay number lives in
`default_tuning.json` (values) + `tuning_schema.json` (per key `type` float|int|bool, `min`,
`max`, `step`, `unit`, `label_en`, `label_pl`), never in code. Keys are `<category>.<name>`
(`vehicles.<id>.<name>`); category decides the scope: **sim** `driving vehicles weapons slowmo
match` (synced in 2P) · **local** `controls camera haptics net audio bot`.

## Files
- `default_tuning.json`, `tuning_schema.json` — shared, append-only (your task's own keys).
- `tuning.gd` — autoload `Tuning` (wraps `TuningConfig`, `game/core/`).

## Public API
- `Tuning.get_value/get_float/get_int/get_bool(key)` — effective value (session > override > default).
- signal `Tuning.tuning_changed(key, value)` — emitted for every effective change (live apply).
- `Tuning.set_value(key, v) -> bool`, `import_patch_json(text) -> PackedStringArray` (all-or-nothing),
  `export_diff_json()`, `reset_tab(category)`, `reset_all()` — overrides saved to
  `user://tuning_overrides.json`, debounced 500 ms on `RealClock`; `save_now()`.
- `Tuning.begin_session(host_diff) -> PackedStringArray`, `end_session()` — 2P Guest session.
- `Tuning.config` — the `TuningConfig` (hashes, `host_sim_diff()`, `is_read_only(key)`).
- `Tuning.register_sandbox_action(id, label_key, callable)`, `unregister_sandbox_action(id)`,
  `sandbox_actions() -> Dictionary`, signal `sandbox_actions_changed` (T-007b sandbox bar).

## Keys so far
`driving.brake_to_reverse_speed_mps`, `driving.boost_*` (meter max/start/cost/recharge/drift
recharge/pad/duration/speed mult), `vehicles.prototype.*` (max_speed, reverse_speed,
engine_force, brake_force, turn_speed, max_hp, mass_kg), `controls.tilt_enabled`,
`controls.debug_gestures`.

## Tests
- `tests/unit/test_tuning_config.gd` (also validates the two project files),
  `tests/unit/test_tuning_autoload.gd`.
