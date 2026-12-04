## Shared "Change controls" submenu (owner request 2026-12-04): steering toggle (tilt / stick)
## plus Re-center tilt, which is enabled ONLY while tilt steering is on — re-centering a disabled
## tilt is meaningless. Used by `PauseMenu` (battle) and `SandboxPause` as a second panel page.
## Writes `controls.tilt_enabled` through `Tuning.set_value` (live `tuning_changed` for the
## controller / zones) and saves immediately, like Settings.
## Public: signals `recenter_requested`, `back_requested`, `tilt_toggled(on)`; `refresh()`.
class_name ControlsSubmenu
extends VBoxContainer

signal recenter_requested
signal back_requested
signal tilt_toggled(on: bool)

@onready var _title: Label = $Title
@onready var _steer: Button = $SteerBtn
@onready var _recenter: Button = $RecenterBtn
@onready var _back: Button = $BackBtn


func _ready() -> void:
	_steer.pressed.connect(_toggle_tilt)
	_recenter.pressed.connect(func() -> void: recenter_requested.emit())
	_back.pressed.connect(func() -> void: back_requested.emit())
	Tuning.tuning_changed.connect(_on_tuning_changed)
	refresh()


func refresh() -> void:
	_title.text = tr("CONTROLS_TITLE")
	var on: bool = Tuning.get_bool("controls.tilt_enabled")
	_steer.text = tr("SANDBOX_STEER") % tr("SANDBOX_STEER_TILT" if on else "SANDBOX_STEER_STICK")
	_recenter.text = tr("SANDBOX_RECENTER")
	_recenter.disabled = not on
	_back.text = tr("CONTROLS_BACK")


func _toggle_tilt() -> void:
	var on: bool = not Tuning.get_bool("controls.tilt_enabled")
	Tuning.set_value("controls.tilt_enabled", on)
	Tuning.save_now()
	refresh()
	tilt_toggled.emit(on)


func _on_tuning_changed(key: String, _value: Variant) -> void:
	if key == "controls.tilt_enabled":
		refresh()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		refresh()
