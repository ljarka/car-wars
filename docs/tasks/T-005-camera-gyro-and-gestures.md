# T-005 — Tilt Steering, Touch Zones, Gestures, Tilt-Off Pads & Haptics

- **Status:** queued (after T-004)
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (§2), [ADR 0011](../decisions/0011-touch-zones-and-gravity-tilt.md), `game/core/tuning_config.gd`, `game/sim/chassis_physics.gd`
- **Touch ONLY:** `game/core/gyro_processor.gd`, `game/core/gesture_recognizer.gd`, `game/core/touch_zones.gd`, `game/input/`, `game/sim/haptics_director.gd`, `game/tests/test_input_controls.gd`

## Goal
`TuningConfig`-driven tilt steering from `Input.get_gravity()`, multi-touch zone ownership,
swipe/double-swipe/fire recognition, tilt-off steer pads, desktop fallbacks, and `HapticsDirector`
tactile waveforms (swipe gear-tick, boost kick, hard landing/ram thud).

## Requirements
1. `GyroProcessor` (`RefCounted`): gravity → landscape roll angle, low-pass smoothing, neutral
   calibration, deadzone / max-tilt / curve exponent, landscape vs. reverse-landscape sign.
2. `TouchZones` (`RefCounted`): per-touch-index zone ownership (top strip / left / right / Special
   rect) per game-design §2.0; split from `controls.touch_split_x`.
3. `GestureRecognizer` (`RefCounted`): DPI-scaled Swipe Up, Double Swipe Up, Swipe Down (left zone
   only) and right-zone tap/hold, using **real-time** windows.
4. `PlayerInputController` (`game/input/`): produces the `PlayerInput` struct (steer, throttle
   state, fire held, boost/special counters) from tilt or tilt-off pads, touch, and `WASD / Shift /
   Space / E`; the same struct is later used by the bot and the network.
5. `HapticsDirector`: priority-guarded waveform player calling `CarWarsNearby.vibrateWaveform(...)`
   on Android (fallback `Input.vibrate_handheld(ms, amplitude)`), scaled by `haptics.*`.
6. Headless `test_input_controls.gd`: gesture thresholds, zone ownership with two simultaneous
   touches, gyro curve & orientation sign, haptics priority/scaling.

## Done when
- `./scripts/verify.sh --quick` green; live changes to `controls.*` immediately affect driving.
