## Capture fixture (T-006b): boot placeholder + the visible `DBG` overlay with a few sample events,
## for `./scripts/capture-scene.sh res://tests/capture/debug_overlay_capture.tscn out.png`.
extends Node

const SAMPLE_POS: Vector3 = Vector3(8.2, 0.5, -4.1)


func _ready() -> void:
	FlightLog.note(FlightRecorder.Category.INP, "SwipeUp -> throttle=DRIVE")
	Authority.emit(&"boost_denied", {"player_slot": 0})
	Authority.emit(&"hit_confirmed", {"target": 1, "dmg": 30, "hp_after": 60, "pos": SAMPLE_POS,
		"source": "ram"})
	DebugOverlay.extra_snapshot = func() -> Dictionary: return {"arena": "arena:sandbox"}
	if not DebugOverlay.visible:
		DebugOverlay.toggle()


func _exit_tree() -> void:
	DebugOverlay.extra_snapshot = Callable()
	if DebugOverlay.visible:
		DebugOverlay.toggle()
