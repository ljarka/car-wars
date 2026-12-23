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
signal permissions_result(granted: bool)
signal host_found(endpoint_id: String, host_name: String)
signal host_lost(endpoint_id: String)
signal peer_connected(endpoint_id: String, peer_name: String)
signal peer_disconnected(endpoint_id: String)
signal packet_received(bytes: PackedByteArray)
signal bandwidth_changed(quality: int)
signal connection_error(reason: String)
signal app_resumed()
signal qr_scanned(text: String)
signal qr_scan_cancelled()
signal qr_scan_error(reason: String)

const SINGLETON_NAME: String = "CarWarsNearby"

var _plugin: Object = null
var _face_cam_running: bool = false
var _ios_qr: IosQrScanner = IosQrScanner.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Engine.has_singleton(SINGLETON_NAME):
		_plugin = Engine.get_singleton(SINGLETON_NAME)
		_connect_plugin_signal("camera_permission_result", _on_camera_permission_result)
		_connect_plugin_signal("face_cam_frame", _on_face_cam_frame)
		_connect_plugin_signal("permissions_result", func(g: bool) -> void: permissions_result.emit(g))
		_connect_plugin_signal("host_found", func(id: String, n: String) -> void: host_found.emit(id, n))
		_connect_plugin_signal("host_lost", func(id: String) -> void: host_lost.emit(id))
		_connect_plugin_signal("peer_connected", func(id: String, n: String) -> void: peer_connected.emit(id, n))
		_connect_plugin_signal("peer_disconnected", func(id: String) -> void: peer_disconnected.emit(id))
		_connect_plugin_signal("packet_received", func(b: PackedByteArray) -> void: packet_received.emit(b))
		_connect_plugin_signal("bandwidth_changed", func(q: int) -> void: bandwidth_changed.emit(q))
		_connect_plugin_signal("connection_error", func(r: String) -> void: connection_error.emit(r))
		_connect_plugin_signal("app_resumed", func() -> void: app_resumed.emit())
		_connect_plugin_signal("qr_scanned", func(t: String) -> void: qr_scanned.emit(t))
		_connect_plugin_signal("qr_scan_cancelled", func() -> void: qr_scan_cancelled.emit())
		_connect_plugin_signal("qr_scan_error", func(r: String) -> void: qr_scan_error.emit(r))


func _process(_delta: float) -> void:
	if not _ios_qr.scanning:
		return
	var res: Dictionary = _ios_qr.poll()
	if res.is_empty():
		return
	var st: String = str(res.get("status", "failed"))
	if st == "ok":
		qr_scanned.emit(str(res.get("text", "")))
	elif st == "cancelled":
		qr_scan_cancelled.emit()
	else:
		qr_scan_error.emit(st)


func _connect_plugin_signal(sig_name: String, cb: Callable) -> void:
	if _plugin != null and _plugin.has_signal(sig_name):
		_plugin.connect(sig_name, cb, CONNECT_DEFERRED)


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


## Real display rotation from the plugin (Godot only reports the requested orientation, ADR 0011);
## on iPhone derived from gravity (`IosRotation`, ADR 0025).
func display_rotation() -> int:
	if OS.has_feature("ios"):
		return IosRotation.current()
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


func has_qr_scanner() -> bool:
	if OS.has_feature("ios"):
		return true
	return bool(_plugin.call("hasQrScanner")) if _plugin != null else false


func start_qr_scan() -> bool:
	if OS.has_feature("ios"):
		return _ios_qr.start()
	return bool(_plugin.call("startQrScan")) if _plugin != null else false


func cancel_qr_scan() -> void:
	if OS.has_feature("ios"):
		_ios_qr.cancel()
	elif _plugin != null:
		_plugin.call("cancelQrScan")


func has_wireless_permissions() -> bool:
	return bool(_plugin.call("hasWirelessPermissions")) if _plugin != null else false


func request_wireless_permissions() -> void:
	if _plugin != null:
		_plugin.call("requestWirelessPermissions")


func is_location_enabled() -> bool:
	return bool(_plugin.call("isLocationEnabled")) if _plugin != null else true


func is_bluetooth_enabled() -> bool:
	return bool(_plugin.call("isBluetoothEnabled")) if _plugin != null else false


func is_wifi_enabled() -> bool:
	return bool(_plugin.call("isWifiEnabled")) if _plugin != null else false


func request_enable_bluetooth() -> void:
	if _plugin != null:
		_plugin.call("requestEnableBluetooth")


func nearby_availability() -> String:
	return str(_plugin.call("getNearbyAvailability")) if _plugin != null else "unavailable"


func open_app_settings() -> void:
	if _plugin != null:
		_plugin.call("openAppSettings")


func open_location_settings() -> void:
	if _plugin != null:
		_plugin.call("openLocationSettings")


func set_nearby_max_in_flight(max_in_flight: int) -> void:
	if _plugin != null:
		_plugin.call("setNearbyMaxInFlight", max_in_flight)


func start_advertising(player_name: String) -> void:
	if _plugin != null:
		_plugin.call("startAdvertising", player_name)


func stop_advertising() -> void:
	if _plugin != null:
		_plugin.call("stopAdvertising")


func start_discovery() -> void:
	if _plugin != null:
		_plugin.call("startDiscovery")


func stop_discovery() -> void:
	if _plugin != null:
		_plugin.call("stopDiscovery")


func connect_to_host(endpoint_id: String, player_name: String) -> void:
	if _plugin != null:
		_plugin.call("connectToHost", endpoint_id, player_name)


func send_nearby_packet(bytes: PackedByteArray, reliable_only: bool) -> bool:
	return bool(_plugin.call("sendPacket", bytes, reliable_only)) if _plugin != null else false


func get_in_flight_payloads() -> int:
	return int(_plugin.call("getInFlightPayloads")) if _plugin != null else 0


func disconnect_nearby() -> void:
	if _plugin != null:
		_plugin.call("disconnectNearby")


func _on_camera_permission_result(granted: bool) -> void:
	camera_permission_result.emit(granted)


func _on_face_cam_frame(jpeg_bytes: PackedByteArray) -> void:
	face_cam_frame.emit(jpeg_bytes)
