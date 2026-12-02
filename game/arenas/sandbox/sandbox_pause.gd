## Sandbox Pause UI (T-007a): top-strip `PAUSE` + `DBG` buttons + panel with Resume, Re-center tilt,
## target-car mode, screen side (Auto / camera left / camera right), reset and `TUNE`. Emits intents
## only; `Sandbox` pauses the tree and acts on them.
## Public: signals `pause_requested`, `debug_requested`, `tune_requested`, `resume_requested`, `recenter_requested`,
## `target_mode_requested`, `screen_requested`, `reset_requested`; `show_panel(on)`,
## `set_target_label(mode_name)`, `set_screen_choice(choice)`.
class_name SandboxPause
extends CanvasLayer

signal pause_requested
signal debug_requested
signal tune_requested
signal resume_requested
signal tilt_requested
signal recenter_requested
signal target_mode_requested
signal reset_requested
signal screen_requested
signal lan_requested

const SCREEN_KEYS: Array[String] = ["SANDBOX_SCREEN_AUTO", "SANDBOX_SCREEN_LEFT", "SANDBOX_SCREEN_RIGHT"]

@onready var _pause_button: Button = $PauseButton
@onready var _debug_button: Button = $DebugButton
@onready var _panel: PanelContainer = $Panel
@onready var _title: Label = $Panel/Box/Title
@onready var _resume: Button = $Panel/Box/Resume
@onready var _tilt: Button = $Panel/Box/Tilt
@onready var _recenter: Button = $Panel/Box/Recenter
@onready var _target: Button = $Panel/Box/Target
@onready var _reset: Button = $Panel/Box/Reset
@onready var _screen: Button = $Panel/Box/Screen
@onready var _tune: Button = $Panel/Box/Tune
@onready var _music: Button = $Panel/Box/MusicRow/Music
@onready var _track: Button = $Panel/Box/MusicRow/Track
@onready var _lan: Button = $Panel/Box/Lan2p


func _ready() -> void:
	_pause_button.text = tr("SANDBOX_PAUSE")
	_debug_button.text = tr("DBG_TITLE")
	_title.text = tr("SANDBOX_PAUSED")
	_resume.text = tr("SANDBOX_RESUME")
	_recenter.text = tr("SANDBOX_RECENTER")
	_reset.text = tr("SANDBOX_RESET")
	_tune.text = tr("SANDBOX_TUNE")
	_lan.text = tr("SANDBOX_LAN_2P")
	_tune.pressed.connect(tune_requested.emit)
	_lan.pressed.connect(lan_requested.emit)
	_pause_button.pressed.connect(pause_requested.emit)
	_debug_button.pressed.connect(debug_requested.emit)
	_resume.pressed.connect(resume_requested.emit)
	_tilt.pressed.connect(tilt_requested.emit)
	_recenter.pressed.connect(recenter_requested.emit)
	_target.pressed.connect(target_mode_requested.emit)
	_reset.pressed.connect(reset_requested.emit)
	_screen.pressed.connect(screen_requested.emit)
	_music.pressed.connect(_on_music_pressed)
	_track.pressed.connect(_on_track_pressed)
	_refresh_music()
	show_panel(false)


func show_panel(on: bool) -> void:
	_panel.visible = on
	_pause_button.visible = not on
	if on:
		_refresh_music()


func set_target_label(mode_name: String) -> void:
	_target.text = tr("SANDBOX_TARGET") % mode_name


## `OrientationLock.Choice` value -> button label.
func set_screen_choice(choice: int) -> void:
	_screen.text = tr("SANDBOX_SCREEN") % tr(SCREEN_KEYS[clampi(choice, 0, SCREEN_KEYS.size() - 1)])


func set_tilt_enabled(enabled: bool) -> void:
	_tilt.text = tr("SANDBOX_STEER") % tr("SANDBOX_STEER_TILT" if enabled else "SANDBOX_STEER_STICK")
	_recenter.disabled = not enabled


func _on_music_pressed() -> void:
	Tuning.set_value("audio.music_enabled", not Tuning.get_bool("audio.music_enabled"))
	_refresh_music()


func _on_track_pressed() -> void:
	var n: int = AudioCatalog.MUSIC_TRACKS.size()
	Tuning.set_value("audio.music_track", (Tuning.get_int("audio.music_track") + 1) % n)
	if not Tuning.get_bool("audio.music_enabled"):
		Tuning.set_value("audio.music_enabled", true)
	_refresh_music()


func _refresh_music() -> void:
	var on: bool = Tuning.get_bool("audio.music_enabled")
	_music.text = tr("PAUSE_MUSIC_ON" if on else "PAUSE_MUSIC_OFF")
	var n: int = AudioCatalog.MUSIC_TRACKS.size()
	var idx: int = posmod(Tuning.get_int("audio.music_track"), n) + 1
	_track.text = tr("PAUSE_TRACK") % [idx, n]
