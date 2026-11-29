# game/core

## Scope
Pure `RefCounted` models and math: tuning, clocks, throttle/boost, `PlayerInput`, `CarState`;
later gesture/tilt/aim math, `FlightRecorder`, sim event schema, `SnapshotState`, net codecs
(`net_codec*.gd`, pre-split), profile. **Purity rule:** never reference scene-tree classes,
`Engine.get_singleton` or `get_tree` (enforced by `scripts/check-boundaries.sh`).

## Files
- `tuning_schema.gd` (`TuningSchema`), `tuning_config.gd` (`TuningConfig`) — ADR 0009.
- `sim_clock.gd` (`SimClock`), `real_clock.gd` (`RealClock`) — specs/game-design.md §3.
- `throttle_state_machine.gd` (`ThrottleStateMachine`), `boost_meter.gd` (`BoostMeter`).
- `player_input.gd` (`PlayerInput`), `car_state.gd` (`CarState`).

## Public API
- `TuningConfig.from_files(schema, defaults)` / `.new(schema_dict, defaults_dict)`; `validate()`,
  `get_value/get_float/get_int/get_bool`, `set_value -> bool`, `default_value`, `overrides()`,
  `load_overrides_json(text)` (sanitizes; problems in `last_errors`), `overrides_json()`,
  `export_diff_json()`, `import_patch_json(text) -> PackedStringArray`, `reset_key/tab/all`,
  `sim_schema_hash()`, `sim_defaults_hash()`, `sim_config_hash()`, `host_sim_diff()`,
  `session_config(host_diff) -> PackedStringArray`, `restore_local_overrides()`, `in_session()`,
  `is_read_only(key)`, `.schema` (`TuningSchema`: `scope_of`, `category_of`, `coerce`,
  `quantize`, `keys`). Gameplay code uses the `Tuning` autoload (`game/config/`) instead.
- `SimClock`: `advance(delta)` per physics step (scaled delta), `now_s()`, `ticks()`, `since(t)`.
- `RealClock` (static): `now_ms()`; virtual in tests (`set_virtual`, `step_virtual_frame`).
- `ThrottleStateMachine.new(config, initial)`: `State {REVERSE=-1, STOP=0, DRIVE=1}`, `state`,
  `swipe_up()`, `swipe_down(forward_speed)`, `double_swipe_up()` (→ bool changed),
  `throttle_axis()`, `is_braking()`, `reset()`.
- `BoostMeter.new(config)`: `value`, `tick(sim_delta, drifting)`, `can_boost()`,
  `try_activate() -> bool`, `add_pad()`, `is_active()`, `remaining_s()`, `speed_multiplier()`,
  `reset_round()`. Owned by the Host in 2P (ADR 0012).
- `PlayerInput`: `steer`, `throttle_state`, `fire_held`, `boost_counter`, `special_counter`
  (one-shots are counters), `copy()`, `equals()`, `boost_presses_since(prev)`.
- `CarState`: `position`, `rotation` (Quaternion), `linear_velocity`, `angular_velocity`,
  `from_transform()`, `transform()`, `copy()`, `lerp_to()`, `distance_to()`.

## Tests
- `tests/unit/test_tuning_config.gd`, `test_throttle.gd`, `test_clocks.gd`.
