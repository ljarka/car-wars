# game/platform

## Scope
`AndroidBridge` autoload — the **only** code allowed to call
`Engine.get_singleton("CarWarsNearby")` (enforced by `check-boundaries.sh`). Every method no-ops on
desktop/headless and returns a neutral value (ADR 0014 item 5).

## Files
- `android_bridge.gd` — autoload `AndroidBridge` (`project.godot` `[autoload]`).

## Public API
- `is_available() -> bool`, `plugin_version() -> String`
- `has_vibrator() -> bool`, `vibrate_waveform(timings_ms: PackedInt32Array,
  amplitudes: PackedInt32Array, repeat := -1) -> bool` (amplitudes 0–255, ≤ 5 s total),
  `cancel_vibration()`
- `external_files_dir() -> String` (app-specific external dir; `user://` path on desktop)
- `acquire_multicast_lock() -> bool`, `release_multicast_lock()` (LAN discovery, T-023)
- `display_rotation() -> int` — real `Surface.ROTATION_*` 0–3, `-1` unavailable (ADR 0011)
- Plugin signals (Nearby, T-009) are connected with `CONNECT_DEFERRED`.

## Tests
- `tests/unit/test_android_bridge.gd` — autoload exists, desktop no-op path.
- Device check (owner): boot placeholder shows the rotation and vibrates on tap.
