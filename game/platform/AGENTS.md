# game/platform

## Scope
`AndroidBridge` autoload — the **only** code allowed to call
`Engine.get_singleton("CarWarsNearby")` (enforced by `check-boundaries.sh`). Every method no-ops on
desktop/headless and returns a neutral value (ADR 0014 item 5).

## Files
- `android_bridge.gd` — autoload `AndroidBridge` (`project.godot` `[autoload]`).
- `ios_rotation.gd` (`IosRotation`) — iPhone landscape side from gravity; used by `display_rotation()`.
- `ios_qr_scanner.gd` (`IosQrScanner`) — file bridge to `ios-plugin/QrScannerBridge.swift` (`AVFoundation`).

## Public API
- `is_available() -> bool`, `plugin_version() -> String`
- `has_vibrator() -> bool`, `vibrate_waveform(timings_ms: PackedInt32Array,
  amplitudes: PackedInt32Array, repeat := -1) -> bool` (amplitudes 0–255, ≤ 5 s total),
  `cancel_vibration()`
- `external_files_dir() -> String` (app-specific external dir; `user://` path on desktop)
- `acquire_multicast_lock() -> bool`, `release_multicast_lock()` (LAN discovery, T-023)
- `display_rotation() -> int` — real `Surface.ROTATION_*` 0–3, `-1` unavailable (ADR 0011)
- Face-Cam (ADR 0020): `has_camera_permission()`, `request_camera_permission()`,
  `has_front_camera()`, `start_face_cam(fps, jpeg_quality, smoothing)`, `stop_face_cam()`,
  `update_face_cam_config(fps, jpeg_quality, smoothing)`, `is_face_cam_running()`.
- Nearby (T-009): `has_wireless_permissions`, `request_wireless_permissions`, `is_location/bluetooth/wifi_enabled`,
  `start/stop_advertising`, `start/stop_discovery`, `connect_to_host`, `send_nearby_packet`, `get_in_flight_payloads`, `disconnect_nearby`.
- QR scanner (Android Camera2+ZXing / iOS AVFoundation): `has_qr_scanner()`, `start_qr_scan()`, `cancel_qr_scan()`.
- Signals (`CONNECT_DEFERRED`): `camera_permission_result`, `face_cam_frame`, `permissions_result`,
  `host_found/lost`, `peer_connected/disconnected`, `packet_received`, `bandwidth_changed`,
  `connection_error`, `qr_scanned`, `qr_scan_cancelled`, `qr_scan_error`.

## Tests
- `tests/unit/test_android_bridge.gd` — autoload exists, desktop no-op path.
- Device check (owner): boot placeholder shows the rotation and vibrates on tap.
