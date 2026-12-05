## T-023 Shared Lobby car picker: one roster carousel (◀ thumbnail ▶) with the car name and its
## P1/P2 paint trim preview (`PaintTrim`). The local player's picker is editable; the peer's is a
## read-only mirror of `lobby_state` (mirror matches allowed — both may pick the same car).
## Public: `configure(role_key, paint_slot, editable)`, `set_car(id)`, `car_id`,
## signal `car_changed(id)`.
class_name LobbyCarPicker
extends VBoxContainer

signal car_changed(car_id: String)

const THUMB_DIR: String = "res://assets/generated/roster/"

var car_id: String = VehicleRegistry.CRUSHER

var _editable: bool = true
var _paint_slot: int = 0
var _role: Label = null
var _thumb: TextureRect = null
var _name: Label = null
var _paint: ColorRect = null
var _prev: Button = null
var _next: Button = null


func _ready() -> void:
	add_theme_constant_override("separation", 6)
	_role = Label.new()
	_role.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_role.add_theme_font_size_override("font_size", 22)
	add_child(_role)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	_prev = Button.new()
	_prev.text = "◀"
	_prev.custom_minimum_size = Vector2(56, 96)
	_prev.add_theme_font_size_override("font_size", 26)
	_prev.pressed.connect(func() -> void: _step(-1))
	row.add_child(_prev)
	_thumb = TextureRect.new()
	_thumb.custom_minimum_size = Vector2(150, 96)
	_thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(_thumb)
	_next = Button.new()
	_next.text = "▶"
	_next.custom_minimum_size = Vector2(56, 96)
	_next.add_theme_font_size_override("font_size", 26)
	_next.pressed.connect(func() -> void: _step(1))
	row.add_child(_next)
	_name = Label.new()
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.add_theme_font_size_override("font_size", 26)
	add_child(_name)
	_paint = ColorRect.new()
	_paint.custom_minimum_size = Vector2(0, 10)
	add_child(_paint)
	set_car(car_id)


func configure(role_key: String, paint_slot: int, editable: bool) -> void:
	_editable = editable
	_paint_slot = paint_slot
	if _role != null:
		_role.text = tr(role_key)
		_prev.visible = editable
		_next.visible = editable
		_paint.color = PaintTrim.color(paint_slot)


func set_car(id: String) -> void:
	if id != "" and not VehicleRegistry.has(id):
		id = VehicleRegistry.PROTOTYPE
	car_id = id
	if _name == null:
		return  # not in tree yet; _ready applies it
	if id == "":
		_name.text = "…"  # peer hasn't picked yet
		_thumb.texture = null
		return
	_name.text = tr(VehicleRegistry.name_key(id))
	var thumb_path: String = THUMB_DIR + "thumb_%s.png" % id
	_thumb.texture = load(thumb_path) as Texture2D if ResourceLoader.exists(thumb_path) else null


func _step(delta: int) -> void:
	if not _editable:
		return
	var roster: Array = GarageScreen.ROSTER
	var idx: int = posmod(roster.find(car_id) + delta, roster.size())
	set_car(str(roster[idx]))
	car_changed.emit(car_id)