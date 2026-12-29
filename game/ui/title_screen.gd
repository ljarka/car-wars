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
signal missions_pressed
signal tournament_pressed

var profile: ProfileStore = null

@onready var _safe: MarginContainer = $Safe
@onready var _nick_edit: LineEdit = $Safe/VBox/TopBar/ProfilePill/ProfileRow/NicknameEdit
@onready var _stats_lbl: Label = $Safe/VBox/TopBar/ProfilePill/ProfileRow/StatsLabel
@onready var _dbg_btn: Button = $Safe/VBox/TopBar/DbgBtn
@onready var _title_lbl: Label = $Safe/VBox/Center/Card/CardBox/TitleLabel
@onready var _tagline_lbl: Label = $Safe/VBox/Center/Card/CardBox/TaglineLabel
@onready var _solo_btn: Button = $Safe/VBox/Center/Card/CardBox/SoloBtn
@onready var _tournament_btn: Button = $Safe/VBox/Center/Card/CardBox/TournamentBtn
@onready var _mp_btn: Button = $Safe/VBox/Center/Card/CardBox/MultiplayerBtn
@onready var _settings_btn: Button = $Safe/VBox/Center/Card/CardBox/SettingsBtn
@onready var _sandbox_btn: Button = $Safe/VBox/Center/Card/CardBox/SandboxBtn
@onready var _missions_btn: Button = $Safe/VBox/Center/Card/CardBox/MissionsBtn


func _ready() -> void:
	if profile == null:
		profile = ProfileStore.load_default()
		profile.apply_locale()
	_apply_safe_area()
	_solo_btn.pressed.connect(func() -> void: solo_pressed.emit())
	_tournament_btn.pressed.connect(func() -> void: tournament_pressed.emit())
	_mp_btn.pressed.connect(func() -> void: multiplayer_pressed.emit())
	_settings_btn.pressed.connect(func() -> void: settings_pressed.emit())
	_sandbox_btn.pressed.connect(func() -> void: sandbox_pressed.emit())
	_missions_btn.pressed.connect(func() -> void: missions_pressed.emit())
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
	_tournament_btn.text = tr("TITLE_TOURNAMENT")
	_mp_btn.text = tr("TITLE_2P")
	_settings_btn.text = tr("TITLE_SETTINGS")
	_sandbox_btn.text = tr("TITLE_SANDBOX")
	_missions_btn.text = tr("TITLE_MISSIONS")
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
	var aspect := AspectRatioContainer.new()
	aspect.set_anchors_preset(Control.PRESET_FULL_RECT)
	aspect.ratio = 1920.0 / 1080.0
	# Same as project `boot_splash/stretch_mode=4` (cover) so the overlay lines up with the native splash.
	aspect.stretch_mode = AspectRatioContainer.STRETCH_COVER
	overlay.add_child(aspect)
	var img := TextureRect.new()
	img.texture = load(BOOT_SPLASH_TEX) as Texture2D
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_SCALE
	aspect.add_child(img)
	var track := ColorRect.new()
	track.color = Color(0.14, 0.16, 0.21, 1.0)
	# Far sides first: set_anchor_and_offset does not push the opposite anchor, so a left/top
	# anchor above the (still 0) right/bottom one would be clamped to 0.
	track.set_anchor_and_offset(SIDE_RIGHT, 0.6193, 0.0)
	track.set_anchor_and_offset(SIDE_LEFT, 0.3802, 0.0)
	track.set_anchor_and_offset(SIDE_BOTTOM, 0.7222, 0.0)
	track.set_anchor_and_offset(SIDE_TOP, 0.7157, 0.0)
	img.add_child(track)
	var fill := ColorRect.new()
	fill.color = Color(1.0, 0.56, 0.14, 1.0)
	fill.set_anchor_and_offset(SIDE_LEFT, 0.0, 0.0)
	fill.set_anchor_and_offset(SIDE_RIGHT, 0.0, 0.0)
	fill.set_anchor_and_offset(SIDE_TOP, 0.0, 0.0)
	fill.set_anchor_and_offset(SIDE_BOTTOM, 1.0, 0.0)
	track.add_child(fill)
	# Wait 2 frames so Android's initial Vulkan/audio startup delta spike does not skip the tween.
	await get_tree().process_frame
	if not is_instance_valid(overlay):
		return
	await get_tree().process_frame
	if not is_instance_valid(overlay):
		return
	var tw: Tween = create_tween().set_ignore_time_scale(true)
	tw.tween_property(fill, "anchor_right", 1.0, 0.85).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(overlay, "modulate:a", 0.0, 0.25).set_ease(Tween.EASE_IN)
	tw.tween_callback(overlay.queue_free)
