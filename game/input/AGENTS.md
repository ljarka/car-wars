# game/input

## Scope
Local player controls (ADR 0005/0011, specs/game-design.md §2): tilt or steer pads, touch zones,
throttle swipes, fire/Special, keyboard; produces `PlayerInput` (`game/core/`). Pure maths lives in
`game/core/` (`GyroProcessor`, `TouchZones`, `GestureRecognizer`, `ThrottleStateMachine`).

## Files
- `player_input_controller.gd` (`PlayerInputController`, Node) — one per local player.
- `orientation_lock.gd` (`OrientationLock`) — per-round landscape lock.

## Public API
- `PlayerInputController`: `current_input() -> PlayerInput` (read each physics tick),
  `forward_speed` (owner sets it every tick; Swipe Down brake-vs-reverse), `calibrate()` (3-2-1 /
  Pause re-center), `throttle`, `gyro`, `zones`, `gestures`; signals
  `gesture_recognized(kind: StringName)` (`swipe_up`, `double_swipe_up`, `swipe_down`,
  `special`), `debug_toggled` (F3), `tune_toggled` (F4). Double Swipe Up / `Shift` = DRIVE +
  `boost_counter += 1` (the BoostMeter owner decides, T-007a). Test hooks: `gravity_source`,
  `gyro_source`, `rotation_source`, `handle_event()`, `configure_zones(area, px_per_dp)`.
- `OrientationLock.lock_current_landscape()` / `unlock()`; `orientation_for_rotation(rotation)`.
- Input actions (`project.godot`): `steer_left` A, `steer_right` D, `throttle_up` W,
  `throttle_down` S, `boost` Shift, `fire` Space, `special` E, `toggle_debug` F3, `toggle_tune` F4.

## Sensor alignment (verified on the pinned 4.6.3 source + emulator)
- `sensor_screen_aligned = true`: `GodotInputHandler.java:780-820` (tag `4.6.3-stable`,
  `platform/android/java/lib/src/main/java/org/godotengine/godot/input/`) rotates sensor vectors by
  the display rotation; `InputEventRunnable.java:328` negates `TYPE_GRAVITY`; JNI/DisplayServer
  pass it to `Input.get_gravity()` unchanged. Landscape upright = `(0, -9.81, 0)`; turning the
  phone clockwise adds `+x` → roll `atan2(g.x, -g.y)` > 0 = steer right.
- Emulator check (API 37, `adb emu sensor set acceleration 9.218:3.355:0`, ROTATION_90): roll
  `+20.0°`; `-3.355` → `-20.0°`. Owner sanity check on a phone: `DBG` raw gravity (T-006b).

## Tests
- `tests/unit/test_input_controls.gd`, `tests/sim/test_tilt_steering.gd` (live `controls.*`).
