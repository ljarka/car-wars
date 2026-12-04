## Capture fixture (owner request 2026-12-04): battle / sandbox Pause with the shared
## "Change controls" submenu open (tilt on / off), for
## `./scripts/capture-scene.sh res://tests/capture/pause_controls_capture.tscn out.png`.
extends Node

const BATTLE_PAUSE: String = "res://ui/pause_menu.tscn"
const SANDBOX_PAUSE: String = "res://arenas/sandbox/sandbox_pause.tscn"

@export var sandbox: bool = false
@export var tilt_on: bool = true

var _tilt_before: bool = true


func _ready() -> void:
	_tilt_before = Tuning.get_bool("controls.tilt_enabled")
	Tuning.set_value("controls.tilt_enabled", tilt_on)
	var pause: CanvasLayer = (load(SANDBOX_PAUSE if sandbox else BATTLE_PAUSE) as PackedScene) \
		.instantiate() as CanvasLayer
	add_child(pause)
	pause.call("show_panel", true)
	var btn_path: String = "Panel/Box/ControlsBtn" if sandbox \
		else "Root/Backdrop/Panel/Box/ControlsBtn"
	(pause.get_node(btn_path) as Button).pressed.emit()


func _exit_tree() -> void:
	Tuning.set_value("controls.tilt_enabled", _tilt_before)
