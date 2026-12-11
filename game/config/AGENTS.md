# game/config

## Scope
Gameplay tuning data + the `Tuning` autoload (ADR 0009). Every gameplay number lives in
`default_tuning.json` (values) + `tuning_schema.json` (per key `type` float|int|bool, `min`,
`max`, `step`, `unit`, `label_en`, `label_pl`), never in code. Keys are `<category>.<name>`
(`vehicles.<id>.<name>`); category decides the scope: **sim** `driving vehicles weapons slowmo
match` (synced in 2P) · **local** `controls camera haptics net audio bot vfx facecam packs`.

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
`driving.brake_to_reverse_speed_mps`, `driving.boost_*` (incl. `boost_idle_throttle`); chassis (T-004b): `driving.suspension_*`,
`wheel_radius_m`, `lateral_grip`, `drift_*`, `turn_full_speed_mps`, `yaw_response`,
`throttle_taper`, `uphill_speed_loss`, `downhill_speed_gain`, `air_drag`, `angular_drag`, `ram_*`, `auto_right_*`; `vehicles.prototype.*`
(max_speed, reverse_speed, engine_force, brake_force, turn_speed, max_hp, mass_kg, half_length_m,
half_width_m, body_height_m, com_offset_y_m); `camera.*` (distance, height, pitch, follow, FOV,
boost FOV, shake, collision margin); `controls.*` (tilt_enabled, debug_gestures, gyro_*,
tilt_invert, touch_split_x, top_strip_frac, special_*, throttle_* slider, stick_*,
tilt_indicator_dp); `haptics.*` (master, gesture tick, throttle rumble, slider notches, hard launch/brake
thresholds, boost kick, weapon recoil, impacts, `ko_rumble_strength`); T-012: `slowmo.*` (ko/impact
scale + ms, cooldown, min_damage, burst_window_ms, ease_out_ms), `driving.wreck_pop_mps` /
`wreck_spin`, `camera.slowmo_focus_weight`, `vfx.*` (smoke/fire HP ratios, hit flash, debris
lifetime/launch, KO explosion scale + trauma, slow-mo vignette). T-013: `vehicles.crusher.*`,
`weapons.compactor_*` (reach, cone, phases, damage/ticks, whiff, drive scale, eject, timeout, tilt,
lag cap, fall height, `simple`), `match.special_*`, `haptics.compactor_crunch_strength`.
T-023: `net.nearby_upgrade_wait_s`, `net.host_list_empty_after_s` (both `local`).
T-027a/b: `packs.max_glb_mb`, `max_triangles`, `max_texture_px`, `max_download_mb`; T-041 `max_materials` (`local`).

## Tests
- `tests/unit/test_tuning_config.gd` (also validates the two project files),
  `tests/unit/test_tuning_autoload.gd`.
