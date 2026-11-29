## Autoload `AndroidBridge` — the ONLY script that touches the `CarWarsNearby` Android singleton
## (ADR 0014 item 5, enforced by check-boundaries.sh). Every method is a safe no-op on desktop /
## headless (`is_available() == false`) and returns a neutral value.
## Public: `is_available()`, `plugin_version()`, `has_vibrator()`,
## `vibrate_waveform(timings_ms, amplitudes, repeat)`, `cancel_vibration()`,
## `external_files_dir()`, `acquire_multicast_lock()`, `release_multicast_lock()`,
## `display_rotation()` (0–3 = Surface.ROTATION_0..270, -1 unavailable).
## Signals from the plugin are connected with CONNECT_DEFERRED (none yet; Nearby in T-009).
extends Node

const SINGLETON_NAME: String = "CarWarsNearby"

var _plugin: Object = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Engine.has_singleton(SINGLETON_NAME):
		_plugin = Engine.get_singleton(SINGLETON_NAME)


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
