## iOS native QR scanner file bridge (used by `AndroidBridge` when `OS.has_feature("ios")`).
## Writes `user://.qr_scan.req` to trigger `ios-plugin/QrScannerBridge.swift` (`AVFoundation`),
## and polls `user://.qr_scan.res` only while a scan is active (0% idle cost).
## Public: `REQ_PATH`, `RES_PATH`, `scanning`, `start() -> bool`, `cancel()`, `poll() -> Dictionary`.
class_name IosQrScanner
extends RefCounted

const REQ_PATH: String = "user://.qr_scan.req"
const RES_PATH: String = "user://.qr_scan.res"

var scanning: bool = false


func start() -> bool:
	_remove(RES_PATH)
	var f: FileAccess = FileAccess.open(REQ_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string("1")
	f.close()
	scanning = true
	return true


func cancel() -> void:
	scanning = false
	_remove(REQ_PATH)
	_remove(RES_PATH)


## Returns `{}` while still waiting, or `{"status": "ok"|"cancelled"|"denied"|"unavailable", "text": "..."}`.
func poll() -> Dictionary:
	if not scanning or not FileAccess.file_exists(RES_PATH):
		return {}
	var raw: String = FileAccess.get_file_as_string(RES_PATH)
	_remove(RES_PATH)
	scanning = false
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {"status": "failed"}


static func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
