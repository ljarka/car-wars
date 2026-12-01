## Autoload `AndroidBridge` — the ONLY script that touches the `CarWarsNearby` Android singleton
## (ADR 0014 item 5, enforced by check-boundaries.sh). Every method is a safe no-op on desktop /
## headless (`is_available() == false`) and returns a neutral value.
## Public: `is_available()`, `plugin_version()`, `has_vibrator()`,
## `vibrate_waveform(timings_ms, amplitudes, repeat)`, `cancel_vibration()`,
## `external_files_dir()`, `acquire_multicast_lock()`, `release_multicast_lock()`,
## `display_rotation()` (0–3 = Surface.ROTATION_0..270, -1 unavailable),
## `has_camera_permission()`, `request_camera_permission()`, `has_front_camera()`,
## `start_face_cam(fps, jpeg_quality, smoothing)`, `stop_face_cam()`,
## `update_face_cam_config(fps, jpeg_quality, smoothing)`.
## Signals: `camera_permission_result(granted)`, `face_cam_frame(jpeg_bytes)` (CONNECT_DEFERRED).
extends Node

signal camera_permission_result(granted: bool)
signal face_cam_frame(jpeg_bytes: PackedByteArray)

const SINGLETON_NAME: String = "CarWarsNearby"

var _plugin: Object = null
var _face_cam_running: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Engine.has_singleton(SINGLETON_NAME):
		_plugin = Engine.get_singleton(SINGLETON_NAME)
		if _plugin.has_signal("camera_permission_result"):
			_plugin.connect("camera_permission_result", _on_camera_permission_result,
				CONNECT_DEFERRED)
		if _plugin.has_signal("face_cam_frame"):
			_plugin.connect("face_cam_frame", _on_face_cam_frame, CONNECT_DEFERRED)


func is_available() -> bool:
	return _plugin != null


func plugin_version() -> String:
	return str(_plugin.call("getPluginVersion")) if _plugin != null else ""


func has_vibrator() -> bool:
	return bool(_plugin.call("hasVibrator")) if _plugin != null else false


## Plays a waveform: `timings_ms[i]` lasts with `amplitudes[i]` (0–255). `repeat` = index to loop
## from, or -1. Returns false when unavailable or the arrays are invalid.
func vibrate_waveform(timings_ms: PackedInt32Array, amplitudes: PackedInt32Array,
		repeat: int = -1) -> bool:
	if _plugin == null:
		return false
	return bool(_plugin.call("vibrateWaveform", timings_ms, amplitudes, repeat))


func cancel_vibration() -> void:
	if _plugin != null:
		_plugin.call("cancelVibration")


## App-specific external files dir (pullable bug reports, ADR 0007); `user://` path on desktop.
func external_files_dir() -> String:
	if _plugin == null:
		return ProjectSettings.globalize_path("user://")
	return str(_plugin.call("getExternalFilesDir"))


func acquire_multicast_lock() -> bool:
	return bool(_plugin.call("acquireMulticastLock")) if _plugin != null else false


func release_multicast_lock() -> void:
	if _plugin != null:
		_plugin.call("releaseMulticastLock")


## Real display rotation from the plugin (Godot only reports the requested orientation, ADR 0011).
func display_rotation() -> int:
	return int(_plugin.call("getDisplayRotation")) if _plugin != null else -1


func has_camera_permission() -> bool:
	return bool(_plugin.call("hasCameraPermission")) if _plugin != null else false


func request_camera_permission() -> void:
	if _plugin != null:
		_plugin.call("requestCameraPermission")


func has_front_camera() -> bool:
	return bool(_plugin.call("hasFrontCamera")) if _plugin != null else false


func start_face_cam(fps: int = 15, jpeg_quality: int = 60, smoothing: float = 0.25) -> bool:
	if _plugin == null:
		return false
	_face_cam_running = bool(_plugin.call("startFaceCam", fps, jpeg_quality, smoothing))
	return _face_cam_running


func stop_face_cam() -> void:
	_face_cam_running = false
	if _plugin != null:
		_plugin.call("stopFaceCam")


func update_face_cam_config(fps: int, jpeg_quality: int, smoothing: float) -> void:
	if _plugin != null and _face_cam_running:
		_plugin.call("updateFaceCamConfig", fps, jpeg_quality, smoothing)


func is_face_cam_running() -> bool:
	return _face_cam_running


func _on_camera_permission_result(granted: bool) -> void:
	camera_permission_result.emit(granted)


func _on_face_cam_frame(jpeg_bytes: PackedByteArray) -> void:
	face_cam_frame.emit(jpeg_bytes)
