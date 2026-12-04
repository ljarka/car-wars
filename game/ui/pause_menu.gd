## `ui:pause` (T-017b): Battle Pause menu — top-right `DBG` + `PAUSE` buttons plus centered overlay
## with Resume, Controls ▸ (shared `ControlsSubmenu` page: tilt/stick toggle + Re-center tilt,
## enabled only while tilt is on), `TUNE` (sim read-only in 2P), `COPY FOR AI`, Music toggle/track,
## and Quit. `PROCESS_MODE_ALWAYS` so buttons respond while Solo is paused; in 2P it is overlay-only.
## Public: `REF_ID`, `show_panel(on)`, `is_panel_open()`, signals `pause_requested`,
## `resume_requested`, `recenter_requested`, `tune_requested`, `debug_requested`, `quit_requested`.
class_name PauseMenu
extends CanvasLayer

const REF_ID: String = "ui:pause"

signal pause_requested
signal resume_requested
signal recenter_requested
signal tune_requested
signal debug_requested
signal quit_requested

@onready var _debug_btn: Button = $Root/TopRight/DebugBtn
@onready var _pause_btn: Button = $Root/TopRight/PauseBtn
@onready var _backdrop: ColorRect = $Root/Backdrop
@onready var _title: Label = $Root/Backdrop/Panel/Box/Title
@onready var _resume: Button = $Root/Backdrop/Panel/Box/ResumeBtn
@onready var _controls_btn: Button = $Root/Backdrop/Panel/Box/ControlsBtn
@onready var _main_page: VBoxContainer = $Root/Backdrop/Panel/Box
@onready var _controls_page: ControlsSubmenu = $Root/Backdrop/Panel/ControlsPage
@onready var _copy_ai: Button = $Root/Backdrop/Panel/Box/CopyAiBtn
@onready var _music: Button = $Root/Backdrop/Panel/Box/MusicRow/MusicBtn
@onready var _track: Button = $Root/Backdrop/Panel/Box/MusicRow/TrackBtn
@onready var _quit: Button = $Root/Backdrop/Panel/Box/QuitBtn


func _ready() -> void:
	_debug_btn.text = tr("DBG_TITLE")
	_pause_btn.text = tr("SANDBOX_PAUSE")
	_title.text = tr("SANDBOX_PAUSED")
	_resume.text = tr("SANDBOX_RESUME")
	_controls_btn.text = tr("PAUSE_CONTROLS")
	_copy_ai.text = tr("DBG_COPY_FOR_AI")
	_quit.text = tr("RESULTS_BACK")
	_debug_btn.pressed.connect(func() -> void: debug_requested.emit())
	_pause_btn.pressed.connect(func() -> void: pause_requested.emit())
	_resume.pressed.connect(func() -> void: resume_requested.emit())
	_controls_btn.pressed.connect(func() -> void: _show_controls(true))
	_controls_page.back_requested.connect(func() -> void: _show_controls(false))
	_controls_page.recenter_requested.connect(func() -> void: recenter_requested.emit())
	_copy_ai.pressed.connect(func() -> void: DebugOverlay.export_report())
	_music.pressed.connect(_toggle_music)
	_track.pressed.connect(_next_track)
	_quit.pressed.connect(func() -> void: quit_requested.emit())
	_sync_music_labels()


func show_panel(on: bool) -> void:
	_backdrop.visible = on
	if on:
		_show_controls(false)
		_sync_music_labels()


func _show_controls(on: bool) -> void:
	_main_page.visible = not on
	_controls_page.visible = on
	if on:
		_controls_page.refresh()


func is_panel_open() -> bool:
	return _backdrop.visible


func _toggle_music() -> void:
	Tuning.set_value("audio.music_enabled", not Tuning.get_bool("audio.music_enabled"))
	_sync_music_labels()


func _next_track() -> void:
	var n: int = maxi(AudioCatalog.MUSIC_TRACKS.size(), 1)
	Tuning.set_value("audio.music_track", (Tuning.get_int("audio.music_track") + 1) % n)
	_sync_music_labels()


func _sync_music_labels() -> void:
	var on: bool = Tuning.get_bool("audio.music_enabled")
	_music.text = tr("PAUSE_MUSIC_ON" if on else "PAUSE_MUSIC_OFF")
	var n: int = maxi(AudioCatalog.MUSIC_TRACKS.size(), 1)
	var idx: int = posmod(Tuning.get_int("audio.music_track"), n) + 1
	_track.text = tr("PAUSE_TRACK") % [idx, n]
