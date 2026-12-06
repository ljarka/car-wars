## Title Screen (`ui:title`, T-019, specs/game-design.md §1).
## Displays player nickname, career W/L stats, Solo vs Bot, 2P Wireless, Settings, Sandbox,
## plus quick `DBG` and `TUNE` pills inside the display safe area.
class_name TitleScreen
extends Control

const REF_ID: String = "ui:title"
const BOOT_SPLASH_TEX: String = "res://assets/boot_splash.png"

static var _boot_played: bool = false

signal solo_pressed
signal multiplayer_pressed
signal settings_pressed
signal sandbox_pressed

var profile: ProfileStore = null

@onready var _safe: MarginContainer = $Safe
@onready var _nick_edit: LineEdit = $Safe/VBox/TopBar/ProfilePill/ProfileRow/NicknameEdit
@onready var _stats_lbl: Label = $Safe/VBox/TopBar/ProfilePill/ProfileRow/StatsLabel
@onready var _dbg_btn: Button = $Safe/VBox/TopBar/DbgBtn
@onready var _title_lbl: Label = $Safe/VBox/Center/Card/CardBox/TitleLabel
@onready var _tagline_lbl: Label = $Safe/VBox/Center/Card/CardBox/TaglineLabel
@onready var _solo_btn: Button = $Safe/VBox/Center/Card/CardBox/SoloBtn
@onready var _mp_btn: Button = $Safe/VBox/Center/Card/CardBox/MultiplayerBtn
@onready var _settings_btn: Button = $Safe/VBox/Center/Card/CardBox/SettingsBtn
@onready var _sandbox_btn: Button = $Safe/VBox/Center/Card/CardBox/SandboxBtn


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
	_nick_edit.text_submitted.connect(_on_nickname_commit)
	_nick_edit.focus_exited.connect(func() -> void: _on_nickname_commit(_nick_edit.text))
	refresh_labels()
	if not _boot_played and DisplayServer.get_name() != "headless":
		_boot_played = true
		_play_boot_splash()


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


## Seamless animated loading bar matching `boot_splash.png` (runs once per launch on real displays).
func _play_boot_splash() -> void:
	var overlay := ColorRect.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0.08, 0.095, 0.135, 1.0)
	add_child(overlay)
	var img := TextureRect.new()
	img.set_anchors_preset(Control.PRESET_FULL_RECT)
	img.texture = load(BOOT_SPLASH_TEX) as Texture2D
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	overlay.add_child(img)
	var vp: Vector2 = get_viewport_rect().size
	var scale_f: float = minf(vp.x / 1920.0, vp.y / 1080.0)
	var img_sz: Vector2 = Vector2(1920.0, 1080.0) * scale_f
	var img_pos: Vector2 = (vp - img_sz) * 0.5
	var full_w: float = (0.6193 - 0.3802) * img_sz.x
	var fill := ColorRect.new()
	fill.color = Color(1.0, 0.52, 0.12, 1.0)
	fill.position = img_pos + Vector2(0.3802 * img_sz.x, 0.7157 * img_sz.y)
	fill.size = Vector2(0.0, maxf(4.0, (0.7222 - 0.7157) * img_sz.y))
	overlay.add_child(fill)
	var tw: Tween = create_tween().set_ignore_time_scale(true)
	tw.tween_property(fill, "size:x", full_w, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(overlay, "modulate:a", 0.0, 0.25).set_ease(Tween.EASE_IN)
	tw.tween_callback(overlay.queue_free)
