## Arena & Bot Difficulty Selector (`ui:arena_select`, T-020, specs/game-design.md §1, §7.2).
## Builds one card per arena registered in `ArenaRegistry` plus Easy / Normal / Hard bot selector.
## `for_2p` (T-023, owner): the Host's pick inside the connected lobby (`LobbyPickFlow`) —
## difficulty hidden, host hint, "READY ▸" confirm. Pages of `PAGE_SIZE` cards (T-032): ◀ / ▶
## beside the grid or a horizontal swipe over it; the selected arena's page opens first.
## `for_sandbox` (T-034): the Sandbox pick — the test field card first, no difficulty, "PLAY".
class_name ArenaSelectScreen
extends Control

const REF_ID: String = "ui:arena_select"
const PAGE_SIZE: int = 4
## Horizontal drag (px) over the grid that turns the page.
const SWIPE_PX: float = 90.0

const ARENA_TEX_DIR: String = "res://assets/generated/textures/"
const ARENA_DESC_KEYS: Dictionary = {
	"desert_canyon": "ARENA_DESC_DESERT_CANYON",
	"scrapyard_ring": "ARENA_DESC_SCRAPYARD_RING",
	"rooftop_helipad": "ARENA_DESC_ROOFTOP_HELIPAD",
	"prairie_farm": "ARENA_DESC_PRAIRIE_FARM",
	"frost_pass": "ARENA_DESC_FROST_PASS",
	"warsaw_bemowo": "ARENA_DESC_WARSAW_BEMOWO",
	"education_town": "ARENA_DESC_EDUCATION_TOWN",
	"sandbox": "ARENA_DESC_TEST_FIELD",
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
var for_sandbox: bool = false
var for_missions: bool = false
var page: int = 0

@onready var _safe: MarginContainer = $Safe
@onready var _back_btn: Button = $Safe/VBox/Header/BackBtn
@onready var _title_lbl: Label = $Safe/VBox/Header/TitleLabel
@onready var _grid: GridContainer = $Safe/VBox/Pager/ArenaGrid
@onready var _prev_btn: Button = $Safe/VBox/Pager/PrevBtn
@onready var _next_btn: Button = $Safe/VBox/Pager/NextBtn
@onready var _page_lbl: Label = $Safe/VBox/Header/PageLabel
@onready var _lib_btn: Button = $Safe/VBox/Header/LibraryBtn
@onready var _diff_lbl: Label = $Safe/VBox/Footer/DiffLabel
@onready var _diff_row: HBoxContainer = $Safe/VBox/Footer/DiffRow
@onready var _fight_btn: Button = $Safe/VBox/Footer/FightBtn

var _cards: Dictionary = {}
## Empty cells after the last card, so a short last page keeps the 2 x 2 card size.
var _fillers: Array[Control] = []
var _diff_btns: Dictionary = {}
var _swipe_from: float = -1.0
var _library: VehicleLibraryScreen = null


func _ready() -> void:
	_apply_safe_area()
	_build_arena_cards()
	_build_difficulty_buttons()
	_back_btn.pressed.connect(func() -> void: back_requested.emit())
	_lib_btn.pressed.connect(open_library)
	_fight_btn.pressed.connect(func() -> void: arena_confirmed.emit(selected_arena, selected_difficulty))
	_prev_btn.pressed.connect(func() -> void: show_page(page - 1))
	_next_btn.pressed.connect(func() -> void: show_page(page + 1))
	_grid.mouse_filter = Control.MOUSE_FILTER_PASS
	_grid.gui_input.connect(_on_grid_input)
	page = page_of(selected_arena)
	refresh_labels()


## Arena ids on the cards: mission arenas in `for_missions`, else battle arenas (+ field in sandbox).
func arena_ids() -> PackedStringArray:
	if for_missions:
		return ArenaRegistry.mission_ids()
	var ids: PackedStringArray = ArenaRegistry.ids(not for_2p)
	if for_sandbox:
		ids.insert(0, SandboxWorld.TEST_FIELD)
	return ids


func page_count() -> int:
	return maxi(1, ceili(float(arena_ids().size()) / PAGE_SIZE))


func page_of(arena_id: String) -> int:
	return floori(float(maxi(0, arena_ids().find(arena_id))) / PAGE_SIZE)


func show_page(index: int) -> void:
	page = clampi(index, 0, page_count() - 1)
	if is_node_ready():
		refresh_labels()


func _on_grid_input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch or ev is InputEventMouseButton:
		var pressed: bool = ev.get("pressed") as bool
		var x: float = (ev.get("position") as Vector2).x
		if pressed:
			_swipe_from = x
		elif _swipe_from >= 0.0:
			var dx: float = x - _swipe_from
			_swipe_from = -1.0
			if absf(dx) >= SWIPE_PX:
				show_page(page + (1 if dx < 0.0 else -1))


func select_arena(arena_id: String) -> void:
	if arena_ids().has(arena_id):
		selected_arena = arena_id
		page = page_of(arena_id)
	if is_node_ready():
		refresh_labels()


func select_difficulty(diff: int) -> void:
	selected_difficulty = diff
	if is_node_ready():
		refresh_labels()


func open_library() -> VehicleLibraryScreen:
	if _library != null:
		return _library
	_library = (load(GaragePacksUi.LIBRARY_SCENE) as PackedScene).instantiate() as VehicleLibraryScreen
	_library.initial_tab = VehicleLibraryScreen.TAB_ARENAS
	_library.closed.connect(_on_library_closed)
	add_child(_library)
	return _library


func _on_library_closed() -> void:
	if _library != null:
		_library.queue_free()
		_library = null
	_rebuild_arena_cards()
	if not arena_ids().has(selected_arena) and not arena_ids().is_empty():
		selected_arena = arena_ids()[0]
	page = page_of(selected_arena)
	refresh_labels()


func _rebuild_arena_cards() -> void:
	for child: Node in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	_cards.clear()
	_fillers.clear()
	_build_arena_cards()


func _build_arena_cards() -> void:
	for id: String in arena_ids():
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
		img.texture = LibraryCardBuilder.arena_texture(id, ARENA_TEX_DIR)
		var name_lbl: Label = Label.new()
		name_lbl.add_theme_font_size_override("font_size", 26)
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var desc_lbl: Label = Label.new()
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_size_override("font_size", 17)
		desc_lbl.add_theme_color_override("font_color", Color(0.92, 0.85, 0.78, 0.88))
		desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for child: Control in [img, name_lbl, desc_lbl]:
			vbox.add_child(child)
		panel.add_child(vbox)
		_grid.add_child(panel)
		_cards[id] = {"panel": panel, "name": name_lbl, "desc": desc_lbl}
	for i: int in page_count() * PAGE_SIZE - arena_ids().size():
		var filler: Control = Control.new()
		filler.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
		filler.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_grid.add_child(filler)
		_fillers.append(filler)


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
	_title_lbl.text = tr("ARENA_SELECT_TITLE_2P" if for_2p else
			("ARENA_SELECT_TITLE_MISSIONS" if for_missions else
			("ARENA_SELECT_TITLE_SANDBOX" if for_sandbox else "ARENA_SELECT_TITLE")))
	_back_btn.text = tr("SETTINGS_BACK")
	_lib_btn.visible = not for_2p
	_lib_btn.text = tr("ARENA_LIBRARY_BTN")
	_diff_lbl.text = tr("ARENA_2P_HOST_HINT" if for_2p else
			("ARENA_MISSIONS_HINT" if for_missions else
			("ARENA_SANDBOX_HINT" if for_sandbox else "ARENA_DIFFICULTY")))
	_diff_row.visible = not for_2p and not for_sandbox and not for_missions
	_fight_btn.text = tr("GARAGE_NEXT_WAIT" if for_2p else
			("ARENA_PLAY" if (for_sandbox or for_missions) else "ARENA_FIGHT"))
	var ids: PackedStringArray = arena_ids()
	_page_lbl.text = "%d / %d" % [page + 1, page_count()] if page_count() > 1 else ""
	_prev_btn.visible = page_count() > 1
	_next_btn.visible = page_count() > 1
	_prev_btn.disabled = page <= 0
	_next_btn.disabled = page >= page_count() - 1
	for filler: Control in _fillers:
		filler.visible = page == page_count() - 1
	for id: String in ids:
		var c: Dictionary = _cards[id] as Dictionary
		(c["panel"] as PanelContainer).visible = page_of(id) == page
		var is_sel: bool = (id == selected_arena)
		var name_lbl: Label = c["name"] as Label
		name_lbl.text = tr("ARENA_TEST_FIELD" if id == SandboxWorld.TEST_FIELD else ArenaRegistry.name_key(id))
		name_lbl.add_theme_color_override("font_color",
				Color(1.0, 0.86, 0.38, 1.0) if is_sel else Color(0.95, 0.88, 0.80, 0.92))
		var desc_text: String = ArenaRegistry.pack_manifest(id).description if ArenaRegistry.is_pack(id) \
			else tr(str(ARENA_DESC_KEYS.get(id, "")))
		(c["desc"] as Label).text = desc_text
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
	var sb: StyleBoxFlat = GarageCarousel.card_style(selected)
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
	_safe.add_theme_constant_override("margin_left", maxi(40, sa.position.x))
	_safe.add_theme_constant_override("margin_top", maxi(24, sa.position.y))
	_safe.add_theme_constant_override("margin_right", maxi(40, int(vp.x) - sa.end.x) if sa.size.x > 0 else 40)
	_safe.add_theme_constant_override("margin_bottom", maxi(24, int(vp.y) - sa.end.y) if sa.size.y > 0 else 24)
