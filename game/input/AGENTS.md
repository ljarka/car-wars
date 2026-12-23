# game/input

## Scope
Local player controls (ADR 0005/0011/0018, specs/game-design.md §2): tilt + bottom-right throttle
slider, or with tilt off a bottom-right stick; fire on the left half, Special bottom-left (sides
mirror to keep driving opposite the front camera, `TouchZones.drive_side_for`); touch zones, fire/Special, keyboard; produces `PlayerInput`
(`game/core/`). Pure maths lives in `game/core/` (`GyroProcessor`, `TouchZones`, `ThrottleSlider`,
`VirtualStick`). Drawing: `ui/hud/drive_controls.gd` (`DriveControls`).

## Files
- `player_input_controller.gd` (`PlayerInputController`, Node) — one per local player.
- `orientation_lock.gd` (`OrientationLock`) — per-round landscape lock.

## Public API
- `PlayerInputController`: `current_input() -> PlayerInput` (read each physics tick),
  `observe_motion(forward_speed, sim_delta)` (owner, every tick: real-acceleration rumble via `AccelFeel`), `calibrate()` (3-2-1 /
  Pause re-center), `slider`, `stick`, `gyro`, `zones`, `tilt_active()`; signals
  `gesture_recognized(kind: StringName)` (`knob_grab`, `boost_tap`, `hard_launch`, `hard_brake`,
  `special`), `debug_toggled` (F3), `tune_toggled` (F4), `look_dragged(relative: Vector2)` (a drag
  started in the drive/fire area — a camera-side FIRE drag is a look-around gesture, a tap still
  fires — or a right-mouse drag, viewport px). Double tap on the knob at the top /
  stick double tap / `Shift` = `boost_counter += 1` (the BoostMeter owner decides, T-007a); `W`/`S`
  move the lever by `controls.throttle_key_step`. Test hooks: `gravity_source`, `gyro_source`,
  `rotation_source`, `handle_event()`, `configure_zones(area, px_per_dp)`.
- Touches are read in `_unhandled_input`: a touch the GUI takes (any visible non-`IGNORE` Control —
  buttons, DBG / TUNE / Pause panels, Face-Cam) never fires or steers. HUD art must stay `IGNORE`.
- `OrientationLock`: `Choice {AUTO, CAMERA_LEFT, CAMERA_RIGHT}` (`controls.screen_orientation`),
  `apply(locked)`, `lock_current_landscape()` / `unlock()`, `fixed_orientation(choice)`,
  `orientation_for_rotation(rotation)`, `auto_lock_orientation(rotation, ios)` (iPhone: ADR 0025).
- Input actions (`project.godot`): `steer_left` A, `steer_right` D, `throttle_up` W,
  `throttle_down` S, `boost` Shift, `fire` Space, `special` E, `cycle_weapon` Q/Tab (`trigger_weapon_cycle()`), `toggle_debug` F3, `toggle_tune` F4.

## Sensor alignment (verified on the pinned 4.6.3 source + emulator)
- `sensor_screen_aligned = true`: `GodotInputHandler.java:780-820` (tag `4.6.3-stable`,
  `platform/android/java/lib/src/main/java/org/godotengine/godot/input/`) rotates sensor vectors by
  the display rotation; `InputEventRunnable.java:328` negates `TYPE_GRAVITY`; JNI/DisplayServer
  pass it to `Input.get_gravity()` unchanged. Landscape upright = `(0, -9.81, 0)`; turning the
  phone clockwise adds `+x` → roll `atan2(g.x, -g.y)` > 0 = steer right.
- Emulator check (API 37, `adb emu sensor set acceleration 9.218:3.355:0`, ROTATION_90): roll
  `+20.0°`; `-3.355` → `-20.0°`. Owner sanity check on a phone: `DBG` raw gravity (T-006b).

- iPhone: Godot 4.8 leaves sensors in the portrait device frame, so `screen_aligned = false` and
  `platform/ios_rotation.gd` supplies the rotation (ADR 0025).

## Tests
- `tests/unit/test_input_controls.gd`, `tests/unit/test_throttle.gd` (slider, stick),
  `tests/sim/test_tilt_steering.gd` (live `controls.*`, touch slider + stick), `tests/sim/test_analog_throttle.gd`.
