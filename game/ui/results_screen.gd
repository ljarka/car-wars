## Match Results & Rematch Screen (`ui:results`, T-019, specs/game-design.md §1).
## Shows match outcome (Victory / Defeat / Draw), round score, damage dealt, career W/L record,
## and Rematch / Back actions inside the display safe area.
class_name ResultsScreen
extends Control

const REF_ID: String = "ui:results"

const WIN_COLOR: Color = Color(1.0, 0.84, 0.34, 1.0)
const LOSS_COLOR: Color = Color(0.96, 0.35, 0.28, 1.0)
const DRAW_COLOR: Color = Color(0.9, 0.86, 0.8, 1.0)

signal rematch_pressed
signal back_pressed

var _outcome: int = 1  # 1 = win, -1 = loss, 0 = draw
var _player_rounds: int = 2
var _opponent_rounds: int = 1
var _damage_dealt: int = 340
var _career_wins: int = 1
var _career_losses: int = 0
var _tournament_stars: int = -1  # -1 = not a tournament fight

@onready var _safe: MarginContainer = $Safe
@onready var _outcome_lbl: Label = $Safe/Center/Card/Box/OutcomeLabel
@onready var _rounds_lbl: Label = $Safe/Center/Card/Box/RoundsLabel
@onready var _damage_lbl: Label = $Safe/Center/Card/Box/DamageLabel
@onready var _record_lbl: Label = $Safe/Center/Card/Box/RecordLabel
@onready var _rematch_btn: Button = $Safe/Center/Card/Box/BtnRow/RematchBtn
@onready var _back_btn: Button = $Safe/Center/Card/Box/BtnRow/BackBtn


func _ready() -> void:
	var env_loc: String = OS.get_environment("CARWARS_LOCALE").strip_edges().to_lower()
	if env_loc in ["en", "pl"]:
		TranslationServer.set_locale(env_loc)
	_apply_safe_area()
	_rematch_btn.pressed.connect(func() -> void: rematch_pressed.emit())
	_back_btn.pressed.connect(func() -> void: back_pressed.emit())
	refresh_labels()


func configure(winner_slot: int, player_slot: int, host_wins: int, guest_wins: int,
		player_damage: int, profile: ProfileStore = null) -> void:
	if winner_slot < 0:
		_outcome = 0
	elif winner_slot == player_slot:
		_outcome = 1
	else:
		_outcome = -1
	_player_rounds = host_wins if player_slot == 0 else guest_wins
	_opponent_rounds = guest_wins if player_slot == 0 else host_wins
	_damage_dealt = maxi(0, player_damage)
	if profile != null:
		_career_wins = profile.wins
		_career_losses = profile.losses
	if is_node_ready():
		refresh_labels()


## T-063: a tournament fight. Won: its stars and one button on to the ladder; else try again.
func show_tournament(stars: int) -> void:
	_tournament_stars = stars
	if is_node_ready():
		refresh_labels()


func refresh_labels() -> void:
	if _outcome > 0:
		_outcome_lbl.text = tr("RESULTS_VICTORY")
		_outcome_lbl.add_theme_color_override("font_color", WIN_COLOR)
	elif _outcome < 0:
		_outcome_lbl.text = tr("RESULTS_DEFEAT")
		_outcome_lbl.add_theme_color_override("font_color", LOSS_COLOR)
	else:
		_outcome_lbl.text = tr("RESULTS_DRAW")
		_outcome_lbl.add_theme_color_override("font_color", DRAW_COLOR)
	_rounds_lbl.text = tr("RESULTS_ROUNDS") % [_player_rounds, _opponent_rounds]
	_damage_lbl.text = tr("RESULTS_DAMAGE") % _damage_dealt
	_record_lbl.text = tr("RESULTS_RECORD") % [_career_wins, _career_losses]
	_rematch_btn.text = tr("RESULTS_REMATCH")
	_back_btn.text = tr("RESULTS_BACK")
	if _tournament_stars >= 0:
		var won: bool = _outcome > 0
		_rematch_btn.visible = not won
		_rematch_btn.text = tr("TOUR_TRY_AGAIN")
		if won:
			for state: String in ["normal", "hover", "pressed"]:
				_back_btn.add_theme_stylebox_override(state, _rematch_btn.get_theme_stylebox(state))
		_back_btn.text = tr("TOUR_NEXT" if won else "TOUR_TO_LADDER")
		_record_lbl.text = TournamentScreen.stars_text(_tournament_stars) if won else tr("TOUR_LOST_HINT")
		_record_lbl.add_theme_font_size_override("font_size", 56 if won else 24)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		refresh_labels()
	elif what == NOTIFICATION_RESIZED and is_node_ready():
		_apply_safe_area()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree():
		back_pressed.emit()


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
