# T-005 — `SpringArm3D` Chase Cam, Landscape Gyro & Swipe/Tap Controls

- **Status:** queued (after T-004)
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (Section 2), [ADR 0005](../decisions/0005-gyro-gestures-and-dual-weapon-slots.md), `game/core/tuning_config.gd`, `game/sim/chassis_physics.gd`
- **Touch ONLY:** `game/core/gyro_processor.gd`, `game/core/gesture_recognizer.gd`, `game/input/`, `game/sim/chase_camera.gd`, `game/sim/haptics_director.gd`, `game/tests/test_input_controls.gd`

## Goal
Connect `TuningConfig`-driven landscape gyro steering, touch swipe/double-swipe/right-tap
recognition, `HapticsDirector` tactile waveforms (swipe gear-tick, boost kick, hard landing/ram
thud), desktop/emulator fallbacks, and the `SpringArm3D` chase camera.

## Requirements
1. `GyroProcessor` (`RefCounted`): neutral zero calibration, `TuningConfig`-driven deadzone/max-tilt/curve-exponent, and `ROTATION_90`/`270` sign support.
2. `GestureRecognizer` (`RefCounted`): DPI-scaled `SwipeUp`, `DoubleSwipeUp`, `SwipeDown`, and right-half tap/hold (ignoring HUD button rects).
3. `PlayerInputController` (`game/input/`): reads `CarWarsNearby.getLandscapeTiltRad()` when available, else `gravity + gyroscope` fusion, plus `WASD / Shift / Space / E` on desktop and optional virtual steer pads.
4. `ChaseCamera` (`SpringArm3D`): live-reactive to `camera.*` keys in `TuningConfig`, Boost FOV kick, `add_trauma(amount)` shake.
5. `HapticsDirector`: priority-guarded waveform player calling `CarWarsNearby.vibrateWaveform(...)` on Android (with `Input.vibrate_handheld` fallback), scaled by `haptics.*` in `TuningConfig`!
6. Headless `test_input_controls.gd` covering gesture, gyro, and haptics priority/scaling logic.

## Done when
- `./scripts/verify.sh --quick` green; live changes to `controls.*` and `camera.*` in `TuningConfig` immediately affect driving & camera.
