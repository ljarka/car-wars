## Title Screen (`ui:title`, T-019, specs/game-design.md §1).
## Displays player nickname, career W/L stats, Solo vs Bot, 2P Wireless, Settings, Sandbox,
## plus quick `DBG` and `TUNE` pills inside the display safe area.
class_name TitleScreen
extends Control

const REF_ID: String = "ui:title"

signal solo_pressed
signal multiplayer_pressed
signal settings_pressed
signal sandbox_pressed

var profile: ProfileStore = null

@onready var _safe: MarginContainer = $Safe
@onready var _nick_edit: LineEdit = $Safe/VBox/TopBar/ProfilePill/ProfileRow/NicknameEdit
@onready var _stats_lbl: Label = $Safe/VBox/TopBar/ProfilePill/ProfileRow/StatsLabel
@onready var _dbg_btn: Button = $Safe/VBox/TopBar/DbgBtn
@onready var _tune_btn: Button = $Safe/VBox/TopBar/TuneBtn
@onready var _title_lbl: Label = $Safe/VBox/Center/Card/CardBox/TitleLabel
@onready var _tagline_lbl: Label = $Safe/VBox/Center/Card/CardBox/TaglineLabel
@onready var _solo_btn: Button = $Safe/VBox/Center/Card/CardBox/PrimaryRow/SoloBtn
@onready var _mp_btn: Button = $Safe/VBox/Center/Card/CardBox/PrimaryRow/MultiplayerBtn
@onready var _settings_btn: Button = $Safe/VBox/Center/Card/CardBox/SecondaryRow/SettingsBtn
@onready var _sandbox_btn: Button = $Safe/VBox/Center/Card/CardBox/SecondaryRow/SandboxBtn


func _ready() -> void:
	if profile == null:
		profile = ProfileStore.load_default()
		profile.apply_locale()
	_apply_safe_area()
	_solo_btn.pressed.connect(func() -> void: solo_pressed.emit())
	_mp_btn.pressed.connect(func() -> void: multiplayer_pressed.emit())
	_settings_btn.pressed.connect(func() -> void: settings_pressed.emit())
	_sandbox_btn.pressed.connect(func() -> void: sandbox_pressed.emit())
	_dbg_btn.pressed.connect(DebugOverlay.toggle)
	_tune_btn.pressed.connect(TuningPanel.open)
	_nick_edit.text_submitted.connect(_on_nickname_commit)
	_nick_edit.focus_exited.connect(func() -> void: _on_nickname_commit(_nick_edit.text))
	refresh_labels()


func set_profile(p: ProfileStore) -> void:
	profile = p
	if is_node_ready():
		refresh_labels()


func refresh_labels() -> void:
	_title_lbl.text = tr("TITLE_GAME")
	_tagline_lbl.text = tr("TITLE_TAGLINE")
	_solo_btn.text = tr("TITLE_SOLO")
	_mp_btn.text = tr("TITLE_2P")
	_settings_btn.text = tr("TITLE_SETTINGS")
	_sandbox_btn.text = tr("TITLE_SANDBOX")
	_dbg_btn.text = tr("TITLE_DBG")
	_tune_btn.text = tr("TITLE_TUNE")
	_nick_edit.placeholder_text = tr("TITLE_NICKNAME_HINT")
	if profile != null:
		_nick_edit.text = profile.nickname
		_stats_lbl.text = tr("TITLE_STATS") % [profile.wins, profile.losses]


func _on_nickname_commit(raw: String) -> void:
	if profile == null:
		return
	profile.nickname = ProfileStore.sanitize_nickname(raw)
	_nick_edit.text = profile.nickname
	profile.save()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		refresh_labels()
	elif what == NOTIFICATION_RESIZED and is_node_ready():
		_apply_safe_area()


func _apply_safe_area() -> void:
	var vp: Vector2 = get_viewport_rect().size
	var sa: Rect2i = DisplayServer.get_display_safe_area()
	var left: int = maxi(40, sa.position.x)
	var top: int = maxi(28, sa.position.y)
	var right: int = maxi(40, int(vp.x) - sa.end.x) if sa.size.x > 0 else 40
	var bottom: int = maxi(28, int(vp.y) - sa.end.y) if sa.size.y > 0 else 28
	_safe.add_theme_constant_override("margin_left", left)
	_safe.add_theme_constant_override("margin_top", top)
	_safe.add_theme_constant_override("margin_right", right)
	_safe.add_theme_constant_override("margin_bottom", bottom)
