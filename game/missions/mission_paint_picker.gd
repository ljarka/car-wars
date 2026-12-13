## Paint Workshop colour picker overlay & car body repainter (T-055): pops up when the player
## returns to the Paint Workshop with the exact coin total, lets them pick one of 6 vibrant colours,
## and repaints both built-in cars (`PrototypeVisual.set_paint`) and downloaded vehicle packs.
## Public: signal `color_picked(color: Color)`, `open()`, `close()`, static `apply_paint(car, color)`.
class_name MissionPaintPicker
extends PanelContainer

signal color_picked(color: Color)

const SWATCHES: Array[Dictionary] = [
	{"pl": "Czerwony", "en": "Red", "col": Color(0.90, 0.14, 0.14)},
	{"pl": "Niebieski", "en": "Blue", "col": Color(0.12, 0.44, 0.94)},
	{"pl": "Zielony", "en": "Green", "col": Color(0.14, 0.74, 0.28)},
	{"pl": "Żółty", "en": "Yellow", "col": Color(0.98, 0.80, 0.10)},
	{"pl": "Fioletowy", "en": "Purple", "col": Color(0.58, 0.22, 0.90)},
	{"pl": "Pomarańczowy", "en": "Orange", "col": Color(0.98, 0.46, 0.08)},
]
const SKIP_MAT_TOKENS: PackedStringArray = [
	"glass", "window", "windshield", "tire", "tyre", "wheel", "rim", "rubber",
	"light", "lamp", "headlight", "taillight", "chrome", "mirror", "plate",
	"interior", "seat", "dash", "grille", "grill", "exhaust", "brake", "black",
]
const PAINT_MAT_TOKENS: PackedStringArray = [
	"paint", "body", "carpaint", "car_paint", "exterior", "lakier", "shell", "coat",
]

var _title: Label = null
var _buttons: Array[Button] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	offset_left = -360.0
	offset_right = 360.0
	offset_top = -185.0
	offset_bottom = 185.0
	visible = false
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	add_child(box)
	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 42)
	box.add_child(_title)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	box.add_child(grid)
	for s: Dictionary in SWATCHES:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(210, 96)
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 28)
		var c: Color = s["col"] as Color
		var sb := StyleBoxFlat.new()
		sb.bg_color = c
		sb.border_color = Color(1.0, 1.0, 1.0, 0.9)
		sb.set_border_width_all(4)
		sb.set_corner_radius_all(14)
		btn.add_theme_stylebox_override("normal", sb)
		var hover := sb.duplicate() as StyleBoxFlat
		hover.bg_color = c.lightened(0.14)
		btn.add_theme_stylebox_override("hover", hover)
		btn.add_theme_stylebox_override("pressed", hover)
		btn.add_theme_color_override("font_color", Color(0.08, 0.08, 0.1) if c.get_luminance() > 0.65 else Color.WHITE)
		btn.pressed.connect(func() -> void:
			close()
			color_picked.emit(c))
		grid.add_child(btn)
		_buttons.append(btn)
	_refresh_labels()


func open() -> void:
	_refresh_labels()
	visible = true


func close() -> void:
	visible = false


func _refresh_labels() -> void:
	var pl: bool = TranslationServer.get_locale().begins_with("pl")
	if _title != null:
		_title.text = "WYBIERZ NOWY KOLOR AUTA!" if pl else "PICK A NEW CAR COLOUR!"
	for i: int in mini(_buttons.size(), SWATCHES.size()):
		_buttons[i].text = str(SWATCHES[i]["pl" if pl else "en"])


## Repaints `car` (both built-in `PrototypeVisual` cars and downloaded glTF vehicle packs).
static func apply_paint(car: ChassisPhysics, color: Color) -> void:
	if car == null:
		return
	var visual: Node = car.get_node_or_null("Visual")
	if visual == null:
		return
	if visual.has_method(&"set_paint"):
		visual.call(&"set_paint", color)
	if visual.get("_paint_material") != null:
		return
	var model: Node = visual.get_node_or_null("Model")
	if model == null:
		return
	var painted: bool = _paint_matching_surfaces(model, color, true)
	if not painted:
		_paint_matching_surfaces(model, color, false)


static func _paint_matching_surfaces(root: Node, color: Color, by_name_only: bool) -> bool:
	var found_any: bool = false
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh == null or _has_token(mi.name.to_lower(), SKIP_MAT_TOKENS):
			continue
		for s: int in mi.mesh.get_surface_count():
			var mat: Material = mi.get_active_material(s)
			if not (mat is BaseMaterial3D):
				continue
			var bm: BaseMaterial3D = mat as BaseMaterial3D
			var mname: String = bm.resource_name.to_lower()
			if _has_token(mname, SKIP_MAT_TOKENS) or bm.albedo_color.a < 0.9:
				continue
			var match_ok: bool = _has_token(mname, PAINT_MAT_TOKENS) if by_name_only \
				else (bm.albedo_color.s > 0.25 or bm.albedo_color.v > 0.22)
			if not match_ok:
				continue
			var copy: BaseMaterial3D = bm.duplicate() as BaseMaterial3D
			copy.albedo_texture = null
			copy.albedo_color = color
			copy.roughness = 0.26
			copy.metallic = 0.28
			copy.clearcoat_enabled = true
			copy.clearcoat = 0.75
			copy.clearcoat_roughness = 0.12
			mi.set_surface_override_material(s, copy)
			found_any = true
	return found_any


static func _has_token(text: String, tokens: PackedStringArray) -> bool:
	for t: String in tokens:
		if text.contains(t):
			return true
	return false


static func sync_world(tree: SceneTree, goal: MissionGoal) -> void:
	var active: bool = goal != null and goal.kind == "paint_shop"
	for n: Node in tree.get_nodes_in_group(&"education_coins"):
		if n is Node3D:
			var idx: int = int(n.get_meta(&"coin_index", -1))
			(n as Node3D).visible = not active or idx < 0 or idx >= goal.collected.size() or not goal.collected[idx]
	for n: Node in tree.get_nodes_in_group(&"paint_shop_price_label"):
		if n is Label3D:
			(n as Label3D).text = "MALOWANIE: %d zł" % goal.price if active else "5 zł · 8 zł · 12 zł"


static func stage_text(goal: MissionGoal) -> String:
	var pl: bool = TranslationServer.get_locale().begins_with("pl")
	if goal.stage == MissionGoal.STAGE_COLLECT_COINS:
		return ("2/3 · Malowanie kosztuje %d zł! Jedź na Ulicę Monet (SE) i zbierz dokładnie %d zł." if pl
			else "2/3 · Paint costs %d zł! Drive to Coin Street (SE) and collect exactly %d zł.") % [goal.price, goal.price]
	if goal.stage == MissionGoal.STAGE_RETURN_SHOP:
		return ("3/3 · Masz dokładnie %d zł! Wróć do Lakierni (S) i wybierz nowy kolor auta." if pl
			else "3/3 · You have exactly %d zł! Return to the Paint Shop (S) to pick a new colour.") % goal.price
	return ""
