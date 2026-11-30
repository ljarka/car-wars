# T-005 — Tilt Steering, Touch Zones, Gestures, Tilt-Off Pads, Orientation Lock & Haptics

- **Status:** done (2026-11-30)
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (§2), [ADR 0011](../decisions/0011-touch-zones-and-gravity-tilt.md), `game/core/AGENTS.md`, `game/sim/AGENTS.md`, `game/platform/AGENTS.md`
- **Touch ONLY:** `game/core/gyro_processor.gd`, `game/core/gesture_recognizer.gd`, `game/core/touch_zones.gd`, `game/input/`, `game/sim/haptics_director.gd`, `game/tests/unit/test_input_controls.gd`, `game/tests/unit/test_haptics.gd`, `game/tests/sim/test_tilt_steering.gd`, `game/core/AGENTS.md`, `game/sim/AGENTS.md`, shared files (`project.godot` input actions + `HapticsDirector` autoload) (`project.godot` input actions)

## Goal
`TuningConfig`-driven tilt steering from `Input.get_gravity()`, multi-touch zone ownership,
swipe/double-swipe/fire recognition, tilt-off steer pads, desktop fallbacks, per-round orientation
lock, and `HapticsDirector` waveforms (swipe gear-tick, boost kick, hard landing/ram thud).

## Requirements
1. `GyroProcessor` (`RefCounted`): gravity → landscape roll angle, low-pass (`gyro_smoothing_hz`),
   optional gyro blend, neutral calibration, deadzone / max-tilt / curve, orientation +
   `sensor_screen_aligned` flag + `tilt_invert` (ADR 0011). Exposes raw values for the `DBG` overlay.
   Confirm `sensor_screen_aligned` by reading the **pinned** engine's Android sensor code
   (`GodotInputHandler.onSensorChanged` rotates by display rotation in 4.5 → `true`), commit the
   value and note the source line in `game/input/AGENTS.md`.
2. `TouchZones` (`RefCounted`): per-touch-index zone ownership (top strip / left / right / Special
   rect) per game-design §2.0, inside a given safe-area rect; split from `controls.touch_split_x`.
3. `GestureRecognizer` (`RefCounted`): DPI-scaled Swipe Up, Double Swipe Up, Swipe Down (left zone
   only) and right-zone tap/hold, **real-time** windows.
4. `PlayerInputController` (`game/input/`) producing `PlayerInput` (T-004a) from tilt or pads
   (`controls.tilt_enabled`), touch, and keyboard
   (`A/D`, `W/S`, `Shift`, `Space`, `E`, `F3`, `F4` input actions); the same struct is used by the
   bot and the network.
5. `OrientationLock` helper (`game/input/`): `lock_current_landscape()` / `unlock()` via
   `DisplayServer.screen_set_orientation`, choosing `SCREEN_LANDSCAPE` vs
   `SCREEN_REVERSE_LANDSCAPE` from `AndroidBridge.get_display_rotation()` (not from
   `screen_get_orientation()`, which returns only the requested mode); called by the countdown
   (T-017a) and the sandbox (T-007a).
6. `HapticsDirector`: priority-guarded waveform player via `AndroidBridge.vibrate_waveform(...)`
   (fallback `Input.vibrate_handheld`), scaled by `haptics.*`, real-time scheduling; reacts to
   `PlayerInput` gestures now and to `Authority.sim_event` from T-006a on.
7. Tests: gesture thresholds, zone ownership with two simultaneous touches, safe-area offset, gyro
   curve × both orientations × both alignment flags × invert, haptics priority/scaling.

## Done when
- `./scripts/verify.sh --quick` green; live changes to `controls.*` immediately affect steering in a
  sim test.

## Hand-off notes (2026-11-30)
- `sensor_screen_aligned = true` confirmed in the 4.6.3 source **and** on the emulator (roll
  +20.0° for a 20° clockwise turn); source lines in `game/input/AGENTS.md`. Note Godot also
  negates `TYPE_GRAVITY`, so `roll = atan2(g.x, -g.y)`.
- `AndroidBridge` method is `display_rotation()` (the brief's `get_display_rotation()` = same).
- `HapticsDirector` is an autoload; gestures play `gear_tick` locally (UI feedback). The boost
  kick/denied blip need the BoostMeter result → wired when the owner of the meter exists (T-007a,
  2P via sim events T-006a).
- Process order: `await process_frame` resumes before the nodes' `_process` of that frame.
