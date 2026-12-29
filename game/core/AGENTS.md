# game/core

## Scope
Pure `RefCounted` models and math (tuning, clocks, input, gestures, aim, events, snapshots, codecs,
profile). **Purity rule:** never reference scene-tree classes, `Engine.get_singleton` or
`get_tree` (enforced by `scripts/check-boundaries.sh`).

## Files
- `tuning_schema.gd` (`TuningSchema`), `tuning_config.gd` (`TuningConfig`) — ADR 0009;
  `tuning_pack_overlay.gd` (`TuningPackOverlay`, ADR 0023: `TuningConfig.packs`).
- `sim_clock.gd` (`SimClock`), `real_clock.gd` (`RealClock`) — specs/game-design.md §3.
- `throttle_slider.gd`, `virtual_stick.gd`, `accel_feel.gd`, `boost_meter.gd`; `player_input.gd`, `car_state.gd`.
- `gyro_processor.gd` (`GyroProcessor`), `touch_zones.gd` (`TouchZones`) — controls maths
  (T-005, see `game/input/AGENTS.md`).
- `sim_event_schema.gd` (`SimEventSchema`), `snapshot_state.gd` (`SnapshotState`) — ADR 0015,
  **shared append-only**; `flight_recorder.gd` (`FlightRecorder`) — docs/debug-protocol.md §3.
- `net_codec.gd`, `net_codec_{input,snapshot,reliable,facecam}.gd`; `face_cam_mode.gd` (`FaceCamMode`).
- `aim_assist.gd` (T-010 cones), `mortar_math.gd` (T-011); `profile_store.gd` (`ProfileStore`, T-019), `tournament_progress.gd` (`TournamentProgress`, T-063: `record_win/record_loss/restart`, stars, record), `graphics_options.gd` (`GraphicsOptions`, T-068: presets + own changes);
  `qr_reed_solomon.gd` (`QrReedSolomon`) + `qr_encoder.gd` (`QrEncoder`, ISO 18004 V1–14 ECC M).

## Public API
- `TuningConfig.from_files(schema, defaults)` / `.new(schema_dict, defaults_dict)`; `validate()`,
  `get_value/get_float/get_int/get_bool`, `set_value -> bool`, `default_value`, `overrides()`,
  `load_overrides_json(text)` (sanitizes; problems in `last_errors`), `overrides_json()`,
  `export_diff_json()`, `import_patch_json(text) -> PackedStringArray`, `reset_key/tab/all`,
  `sim_schema_hash()`, `sim_defaults_hash()`, `sim_config_hash()`, `host_sim_diff()`,
  `session_config(host_diff) -> PackedStringArray`, `restore_local_overrides()`, `in_session()`,
  `is_read_only(key)`, `.schema` (`TuningSchema`: `scope_of`, `category_of`, `coerce`,
  `quantize`, `keys`), `.packs` (`register(id, physics)`, `unregister`, `has`, `fields()`,
  `pack_hash(id)`; read first, outside every hash). Gameplay code uses the `Tuning` autoload.
- `SimClock`: `advance(delta)` per physics step (scaled delta), `now_s()`, `ticks()`, `since(t)`.
- `RealClock` (static): `now_ms()`; virtual in tests (`set_virtual`, `step_virtual_frame`).
- `ThrottleSlider.new(config)`: `value` (-1..1), `configure(track, knob_r)`, `grab(index, pos, now_ms)` /
  `drag(index, pos)` -> `Event` flags (`GRAB BOOST DETENT`), `release`, `nudge`, `knob_center()`, `at_top()`.
  `VirtualStick`: `grab/drag/release`, `steer()`, `throttle()`. `AccelFeel.update(speed, lever, dt) -> Kind`.
- `BoostMeter.new(config)`: `value`, `tick(sim_delta, drifting)`, `can_boost()`,
  `try_activate() -> bool`, `add_pad()`, `is_active()`, `remaining_s()`, `speed_multiplier()`,
  `reset_round()`. Owned by the Host in 2P (ADR 0012).
- `PlayerInput`: `steer`, `throttle` (-1..1 lever), `fire_held`, `boost_counter`, `special_counter`,
  `weapon_cycle_counter` (one-shots are counters), `copy()`, `equals()`, `*_presses_since(prev)`.
- `GyroProcessor.new(config, screen_aligned)`: `update(gravity, gyro, real_dt, rotation) -> steer`,
  `calibrate()`, `try_auto_center(now_ms)`, raw `raw_gravity/raw_roll_deg/filtered_roll_deg/neutral_deg/steer` (for `DBG`).
- `TouchZones.new(config)`: `Zone {NONE, TOP, LEFT, RIGHT, SPECIAL, PAD_LEFT, PAD_RIGHT}`,
  `configure(safe_area, px_per_dp, tilt_enabled)`, `begin/zone_of/end(index)`, `active_in(zone)`.
- `GestureRecognizer.new(config, px_per_dp)`: `Gesture {NONE, SWIPE_UP, DOUBLE_SWIPE_UP,
  SWIPE_DOWN}`, `touch_down/move/up(index, pos, now_ms)` (RealClock ms).
- `SimEventSchema` (static): `KINDS` (kind -> {field: int|float|bool|string|vec3}), `CATEGORY`,
  `normalize(kind, data)`, `validate(kind, data) -> errors`, `make_envelope`, `envelope_to_wire`
  (vec3 -> array), `parse_envelope(json_dict)`. New kinds: add to `KINDS` + `CATEGORY`.
- `SnapshotState`: header (`match_id_hash snapshot_seq sim_tick last_input_seq round_time_ms
  match_phase round_index time_scale_percent intact_props_mask active_pickups_mask`), `cars`
  (2-4 x `Car`, `resize_cars`, `grabber`), `projectiles` (`add_projectile` <= 16), `Flag`, `has_flag/set_flag`, `copy()`.
- `FlightRecorder`: `Category {INP PHY WPN VFX NET ERR}`, 150-entry ring, `record`,
  `record_sim_event`, `entries(n)`, `format_line`, `format_markdown_report(category, snapshot)`.
- `CarState`: `position`, `rotation` (Quaternion), `linear_velocity`, `angular_velocity`, `copy()`, `lerp_to()`, `distance_to()`.
- `QrEncoder`: `encode(text) -> {size, version, modules}`, `to_image(text, module_px, quiet_modules) -> Image`.

## Tests
- `tests/unit/test_tuning_config.gd`, `test_throttle.gd`, `test_clocks.gd`, `test_input_controls.gd`, `test_sim_events.gd`, `test_flight_recorder.gd`, `test_authority_hooks.gd`, `test_aim_assist.gd`, `test_mortar_math.gd`, `test_profile_and_i18n.gd`, `test_graphics_options.gd`, `test_library_qr.gd`.
