## Sandbox Pause UI (T-007a): top-strip `PAUSE` + `DBG` buttons + panel with Resume, Re-center tilt,
## target-car mode, reset and `TUNE`. Emits intents only; `Sandbox` pauses the tree and acts on them.
## Public: signals `pause_requested`, `debug_requested`, `tune_requested`, `resume_requested`, `recenter_requested`,
## `target_mode_requested`, `reset_requested`; `show_panel(on)`, `set_target_label(mode_name)`.
class_name SandboxPause
extends CanvasLayer

signal pause_requested
signal debug_requested
signal tune_requested
signal resume_requested
signal recenter_requested
signal target_mode_requested
signal reset_requested

@onready var _pause_button: Button = $PauseButton
@onready var _debug_button: Button = $DebugButton
@onready var _panel: PanelContainer = $Panel
@onready var _title: Label = $Panel/Box/Title
@onready var _resume: Button = $Panel/Box/Resume
@onready var _recenter: Button = $Panel/Box/Recenter
@onready var _target: Button = $Panel/Box/Target
@onready var _reset: Button = $Panel/Box/Reset
@onready var _tune: Button = $Panel/Box/Tune


func _ready() -> void:
	_pause_button.text = tr("SANDBOX_PAUSE")
	_debug_button.text = tr("DBG_TITLE")
	_title.text = tr("SANDBOX_PAUSED")
	_resume.text = tr("SANDBOX_RESUME")
	_recenter.text = tr("SANDBOX_RECENTER")
	_reset.text = tr("SANDBOX_RESET")
	_tune.text = tr("SANDBOX_TUNE")
	_tune.pressed.connect(tune_requested.emit)
	_pause_button.pressed.connect(pause_requested.emit)
	_debug_button.pressed.connect(debug_requested.emit)
	_resume.pressed.connect(resume_requested.emit)
	_recenter.pressed.connect(recenter_requested.emit)
	_target.pressed.connect(target_mode_requested.emit)
	_reset.pressed.connect(reset_requested.emit)
	show_panel(false)


func show_panel(on: bool) -> void:
	_panel.visible = on
	_pause_button.visible = not on


func set_target_label(mode_name: String) -> void:
	_target.text = tr("SANDBOX_TARGET") % mode_name
