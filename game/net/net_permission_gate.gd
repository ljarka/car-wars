## Lazy Nearby permission gate for a 2P Host / Find-Host tap, shared by `LobbyJoinPanel` and
## `NetSpike`: asks `AndroidBridge` once when the wireless permissions are missing, ignores extra
## taps while the dialog is open, then runs the action anyway (denied = LAN only).
## Public: `request(action)`; signals `run(action)`, `status(text_key)`
## (`NET_PERM_REQUESTING` / `NET_PERM_DENIED_LAN_ONLY`).
class_name NetPermissionGate
extends Node

signal run(action: String)
signal status(text_key: String)

var _pending_action: String = ""


func _ready() -> void:
	if AndroidBridge != null and not AndroidBridge.permissions_result.is_connected(_on_permissions_result):
		AndroidBridge.permissions_result.connect(_on_permissions_result)


func _exit_tree() -> void:
	if AndroidBridge != null and AndroidBridge.permissions_result.is_connected(_on_permissions_result):
		AndroidBridge.permissions_result.disconnect(_on_permissions_result)


func request(action: String) -> void:
	if _pending_action != "":
		return  # a permission request is already in flight; extra taps must not stack requests
	if AndroidBridge != null and AndroidBridge.is_available() and not AndroidBridge.has_wireless_permissions():
		_pending_action = action
		status.emit("NET_PERM_REQUESTING")
		AndroidBridge.request_wireless_permissions()
		return
	run.emit(action)


func _on_permissions_result(granted: bool) -> void:
	var act: String = _pending_action
	_pending_action = ""
	if act == "":
		return
	if not granted:
		status.emit("NET_PERM_DENIED_LAN_ONLY")
	run.emit(act)
