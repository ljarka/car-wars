## Solo tournament ladder (`ui:tournament`, T-063, specs/game-design.md §1.2): five cards with the
## arena, the rival, its car and level, the stars already won, the player's car and the next step;
## once all five are won, the finish with stars, time and record. Shows `TournamentProgress` only:
## `TournamentFlow` changes it.
## Public: `REF_ID`, `configure(progress, car_id)`, `refresh()`, signals.
class_name TournamentScreen
extends Control

const REF_ID: String = "ui:tournament"
const ARENA_TEX_DIR: String = "res://assets/generated/textures/"
const DIFF_KEYS: PackedStringArray = ["BOT_EASY", "BOT_NORMAL", "BOT_HARD"]
const GOLD: Color = Color(1.0, 0.84, 0.34)
const PLAIN: Color = Color(0.95, 0.88, 0.80, 0.92)
const BOSS_RED: Color = Color(1.0, 0.42, 0.30)
## Fights still ahead are dimmed, never hidden.
const AHEAD: Color = Color(1.0, 1.0, 1.0, 0.55)

signal back_requested
signal car_change_requested
signal fight_requested
signal restart_requested

var progress: TournamentProgress = TournamentProgress.new()
var car_id: String = VehicleRegistry.CRUSHER

var _cards: Array[Dictionary] = []
var _confirm_restart: bool = false

@onready var _safe: MarginContainer = $Safe
@onready var _back_btn: Button = $Safe/VBox/Header/BackBtn
@onready var _title_lbl: Label = $Safe/VBox/Header/TitleLabel
@onready var _record_lbl: Label = $Safe/VBox/Header/RecordLabel
@onready var _ladder: HBoxContainer = $Safe/VBox/Ladder
@onready var _status_lbl: Label = $Safe/VBox/StatusLabel
@onready var _hint_lbl: Label = $Safe/VBox/HintLabel
@onready var _car_thumb: TextureRect = $Safe/VBox/Footer/CarThumb
@onready var _car_btn: Button = $Safe/VBox/Footer/CarBtn
@onready var _restart_btn: Button = $Safe/VBox/Footer/RestartBtn
@onready var _fight_btn: Button = $Safe/VBox/Footer/FightBtn


func _ready() -> void:
	_apply_safe_area()
	for i: int in TournamentFlow.LADDER.size():
		_cards.append(_build_card(TournamentFlow.LADDER[i]))
	_back_btn.pressed.connect(func() -> void: back_requested.emit())
	_car_btn.pressed.connect(func() -> void: car_change_requested.emit())
	_restart_btn.pressed.connect(_on_restart)
	_fight_btn.pressed.connect(func() -> void:
		if progress.is_complete():
			restart_requested.emit()
		else:
			fight_requested.emit())
	refresh()


## Before the screen enters the tree.
func configure(p_progress: TournamentProgress, p_car_id: String) -> void:
	progress = p_progress
	car_id = p_car_id


func refresh() -> void:
	_confirm_restart = false
	var done: bool = progress.is_complete()
	_back_btn.text = tr("SETTINGS_BACK")
	_title_lbl.text = tr("TOUR_WON_TITLE" if done else "TOUR_TITLE")
	_record_lbl.text = tr("TOUR_RECORD") % [progress.best_stars, _max_stars(),
			TournamentProgress.time_text(progress.best_time_s)] if progress.has_record() else ""
	_status_lbl.text = tr("TOUR_STATUS") % [progress.total_stars(), _max_stars(),
			TournamentProgress.time_text(progress.time_s)]
	if done and progress.new_record:
		_status_lbl.text += "   ·   " + tr("TOUR_NEW_RECORD")
	_status_lbl.add_theme_color_override("font_color", GOLD if done else PLAIN)
	_hint_lbl.text = tr("TOUR_HINT")
	_hint_lbl.visible = not done
	_car_thumb.texture = GarageCarousel.thumbnail(car_id)
	_car_btn.text = tr("TOUR_CHANGE_CAR") % tr(VehicleRegistry.name_key(car_id))
	_restart_btn.text = tr("TOUR_RESTART")
	_restart_btn.visible = progress.is_started() and not done
	_fight_btn.text = tr("TOUR_NEW") if done else tr("TOUR_FIGHT") % (progress.fight() + 1)
	for i: int in _cards.size():
		_refresh_card(i)


func _refresh_card(i: int) -> void:
	var rival: Dictionary = TournamentFlow.LADDER[i]
	var card: Dictionary = _cards[i]
	var next: bool = i == progress.fight()
	var won: bool = i < progress.fight()
	var boss: bool = TournamentFlow.is_boss(i)
	var panel: PanelContainer = card["panel"] as PanelContainer
	panel.add_theme_stylebox_override("panel", GarageCarousel.card_style(next))
	panel.modulate = Color.WHITE if (next or won) else AHEAD
	(card["number"] as Label).text = tr("TOUR_FINAL") if boss else tr("TOUR_FIGHT_NUMBER") % (i + 1)
	(card["name"] as Label).text = tr(str(rival["name"]))
	(card["name"] as Label).add_theme_color_override("font_color", BOSS_RED if boss else GOLD)
	(card["arena"] as Label).text = tr(ArenaRegistry.name_key(str(rival["arena"])))
	(card["level"] as Label).text = "%s · %s" % [tr(VehicleRegistry.name_key(str(rival["car"]))),
			tr("TOUR_BOSS" if boss else DIFF_KEYS[int(rival["difficulty"])])]
	var stars: int = progress.stars[i] if won else 0
	(card["stars"] as Label).text = stars_text(stars)
	(card["stars"] as Label).add_theme_color_override("font_color", GOLD if won else PLAIN)


static func stars_text(stars: int) -> String:
	return "★".repeat(stars) + "☆".repeat(TournamentProgress.MAX_STARS - stars)


func _max_stars() -> int:
	return TournamentProgress.FIGHTS * TournamentProgress.MAX_STARS


## The first tap asks, the second one starts over.
func _on_restart() -> void:
	if _confirm_restart:
		restart_requested.emit()
		return
	_confirm_restart = true
	_restart_btn.text = tr("TOUR_RESTART_SURE")


func _build_card(rival: Dictionary) -> Dictionary:
	var panel: PanelContainer = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var card: Dictionary = {"panel": panel}
	card["number"] = _add_label(box, 22)
	_add_picture(box, LibraryCardBuilder.arena_texture(str(rival["arena"]), ARENA_TEX_DIR),
			TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	card["arena"] = _add_label(box, 20)
	_add_picture(box, GarageCarousel.thumbnail(str(rival["car"])), TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	card["name"] = _add_label(box, 30)
	card["level"] = _add_label(box, 20)
	card["stars"] = _add_label(box, 40)
	_ladder.add_child(panel)
	return card


static func _add_label(box: VBoxContainer, font_size: int) -> Label:
	var lbl: Label = Label.new()
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", font_size)
	box.add_child(lbl)
	return lbl


static func _add_picture(box: VBoxContainer, tex: Texture2D, stretch: TextureRect.StretchMode) -> void:
	var img: TextureRect = TextureRect.new()
	img.texture = tex
	img.size_flags_vertical = Control.SIZE_EXPAND_FILL
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = stretch
	img.clip_contents = true
	box.add_child(img)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		refresh()
	elif what == NOTIFICATION_RESIZED and is_node_ready():
		_apply_safe_area()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree():
		back_requested.emit()


func _apply_safe_area() -> void:
	var vp: Vector2 = get_viewport_rect().size
	var sa: Rect2i = DisplayServer.get_display_safe_area()
	_safe.add_theme_constant_override("margin_left", maxi(40, sa.position.x))
	_safe.add_theme_constant_override("margin_top", maxi(24, sa.position.y))
	_safe.add_theme_constant_override("margin_right", maxi(40, int(vp.x) - sa.end.x) if sa.size.x > 0 else 40)
	_safe.add_theme_constant_override("margin_bottom", maxi(24, int(vp.y) - sa.end.y) if sa.size.y > 0 else 24)
