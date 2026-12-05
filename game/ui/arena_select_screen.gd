## Arena & Bot Difficulty Selector (`ui:arena_select`, T-020, specs/game-design.md §1, §7.2).
## Builds one card per arena registered in `ArenaRegistry` plus Easy / Normal / Hard bot selector.
## `for_2p` (T-023, owner): same screen for 2P — difficulty hidden, "TO LOBBY ▸" confirm, hint
## that the Host's arena applies; the pick feeds `SceneRouter.selected_arena` for the lobby.
class_name ArenaSelectScreen
extends Control

const REF_ID: String = "ui:arena_select"

const ARENA_TEX_DIR: String = "res://assets/generated/textures/"
const ARENA_DESC_KEYS: Dictionary = {
	"desert_canyon": "ARENA_DESC_DESERT_CANYON",
	"scrapyard_ring": "ARENA_DESC_SCRAPYARD_RING",
	"rooftop_helipad": "ARENA_DESC_ROOFTOP_HELIPAD",
	"prairie_farm": "ARENA_DESC_PRAIRIE_FARM",
}
const DIFF_SPECS: Array = [
	{"val": BotBrain.Difficulty.EASY, "key": "BOT_EASY"},
	{"val": BotBrain.Difficulty.NORMAL, "key": "BOT_NORMAL"},
	{"val": BotBrain.Difficulty.HARD, "key": "BOT_HARD"},
]

signal arena_confirmed(arena_id: String, difficulty: int)
signal back_requested

var selected_arena: String = ArenaRegistry.DESERT_CANYON
var selected_difficulty: int = BotBrain.Difficulty.NORMAL
var for_2p: bool = false

@onready var _safe: MarginContainer = $Safe
@onready var _back_btn: Button = $Safe/VBox/Header/BackBtn
@onready var _title_lbl: Label = $Safe/VBox/Header/TitleLabel
@onready var _grid: GridContainer = $Safe/VBox/ArenaGrid
@onready var _diff_lbl: Label = $Safe/VBox/Footer/DiffLabel
@onready var _diff_row: HBoxContainer = $Safe/VBox/Footer/DiffRow
@onready var _fight_btn: Button = $Safe/VBox/Footer/FightBtn

var _cards: Dictionary = {}
var _diff_btns: Dictionary = {}


func _ready() -> void:
	_apply_safe_area()
	_build_arena_cards()
	_build_difficulty_buttons()
	_back_btn.pressed.connect(func() -> void: back_requested.emit())
	_fight_btn.pressed.connect(func() -> void: arena_confirmed.emit(selected_arena, selected_difficulty))
	refresh_labels()


func select_arena(arena_id: String) -> void:
	if ArenaRegistry.has(arena_id):
		selected_arena = arena_id
	if is_node_ready():
		refresh_labels()


func select_difficulty(diff: int) -> void:
	selected_difficulty = diff
	if is_node_ready():
		refresh_labels()


func _build_arena_cards() -> void:
	for id: String in ArenaRegistry.ids():
		var panel: PanelContainer = PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		panel.mouse_filter = Control.MOUSE_FILTER_STOP
		panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		panel.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed \
					and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				select_arena(id))
		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 8)
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var img: TextureRect = TextureRect.new()
		img.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		img.size_flags_vertical = Control.SIZE_EXPAND_FILL
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		img.clip_contents = true
		img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		img.texture = load(ARENA_TEX_DIR + "arena_%s.png" % id) as Texture2D
		var name_lbl: Label = Label.new()
		name_lbl.add_theme_font_size_override("font_size", 26)
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var desc_lbl: Label = Label.new()
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_size_override("font_size", 17)
		desc_lbl.add_theme_color_override("font_color", Color(0.92, 0.85, 0.78, 0.88))
		desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(img)
		vbox.add_child(name_lbl)
		vbox.add_child(desc_lbl)
		panel.add_child(vbox)
		_grid.add_child(panel)
		_cards[id] = {"panel": panel, "name": name_lbl, "desc": desc_lbl}


func _build_difficulty_buttons() -> void:
	for spec: Dictionary in DIFF_SPECS:
		var val: int = int(spec["val"])
		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(140, 62)
		btn.add_theme_font_size_override("font_size", 21)
		btn.pressed.connect(func() -> void: select_difficulty(val))
		_diff_row.add_child(btn)
		_diff_btns[val] = {"btn": btn, "key": str(spec["key"])}


func refresh_labels() -> void:
	_title_lbl.text = tr("ARENA_SELECT_TITLE_2P" if for_2p else "ARENA_SELECT_TITLE")
	_back_btn.text = tr("SETTINGS_BACK")
	_diff_lbl.text = tr("ARENA_2P_HINT") if for_2p else tr("ARENA_DIFFICULTY")
	_diff_row.visible = not for_2p
	_fight_btn.text = tr("ARENA_NEXT_2P" if for_2p else "ARENA_FIGHT")
	for id: String in ArenaRegistry.ids():
		var c: Dictionary = _cards[id] as Dictionary
		var is_sel: bool = (id == selected_arena)
		var name_lbl: Label = c["name"] as Label
		name_lbl.text = tr(ArenaRegistry.name_key(id))
		name_lbl.add_theme_color_override("font_color",
				Color(1.0, 0.86, 0.38, 1.0) if is_sel else Color(0.95, 0.88, 0.80, 0.92))
		(c["desc"] as Label).text = tr(str(ARENA_DESC_KEYS.get(id, "")))
		(c["panel"] as PanelContainer).add_theme_stylebox_override("panel", _card_style(is_sel))
	for val: int in _diff_btns.keys():
		var d: Dictionary = _diff_btns[val] as Dictionary
		var btn: Button = d["btn"] as Button
		var is_sel: bool = (val == selected_difficulty)
		btn.text = tr(str(d["key"]))
		btn.disabled = false
		var sb: StyleBoxFlat = _diff_style(is_sel)
		for st: String in ["normal", "hover", "pressed", "focus"]:
			btn.add_theme_stylebox_override(st, sb)
		btn.add_theme_color_override("font_color",
				Color(1.0, 0.88, 0.42, 1.0) if is_sel else Color(0.76, 0.69, 0.63, 0.85))
		btn.add_theme_color_override("font_hover_color", Color(1.0, 0.92, 0.60, 1.0))


static func _diff_style(selected: bool) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.20, 0.12, 0.07, 0.98) if selected else Color(0.11, 0.07, 0.06, 0.90)
	sb.border_width_bottom = 4 if selected else 0
	sb.border_color = Color(1.0, 0.58, 0.12, 1.0)
	sb.skew = Vector2(0.14, 0.0)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 18.0
	sb.content_margin_right = 18.0
	return sb


static func _card_style(selected: bool) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.10, 0.06, 0.96) if selected else Color(0.09, 0.06, 0.05, 0.92)
	sb.border_color = Color(1.0, 0.56, 0.10, 1.0) if selected else Color(0.42, 0.28, 0.19, 0.72)
	sb.set_border_width_all(4 if selected else 2)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 14.0
	sb.content_margin_bottom = 12.0
	return sb


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		refresh_labels()
	elif what == NOTIFICATION_RESIZED and is_node_ready():
		_apply_safe_area()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree():
		back_requested.emit()


func _apply_safe_area() -> void:
	var vp: Vector2 = get_viewport_rect().size
	var sa: Rect2i = DisplayServer.get_display_safe_area()
	var left: int = maxi(40, sa.position.x)
	var top: int = maxi(24, sa.position.y)
	var right: int = maxi(40, int(vp.x) - sa.end.x) if sa.size.x > 0 else 40
	var bottom: int = maxi(24, int(vp.y) - sa.end.y) if sa.size.y > 0 else 24
	_safe.add_theme_constant_override("margin_left", left)
	_safe.add_theme_constant_override("margin_top", top)
	_safe.add_theme_constant_override("margin_right", right)
	_safe.add_theme_constant_override("margin_bottom", bottom)
