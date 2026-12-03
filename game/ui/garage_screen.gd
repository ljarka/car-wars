## 3D Turntable Vehicle Garage (`ui:garage`, T-020, specs/game-design.md §1, §5).
## Displays all 5 roster cars on a rotating 3D pedestal in a SubViewport (P1 trim), a bottom
## thumbnail carousel with left/right arrows and orange selection border, live stat bars from
## the active TuningConfig, Special name & description, and a `TUNE` button.
class_name GarageScreen
extends Control

const REF_ID: String = "ui:garage"

const ROSTER: Array = [
	VehicleRegistry.CRUSHER,
	VehicleRegistry.INTERCEPTOR,
	VehicleRegistry.BRUISER,
	VehicleRegistry.VIPER,
	VehicleRegistry.PROTOTYPE,
]
const ROSTER_DIR: String = "res://assets/generated/roster/"
const SPECIAL_KEYS: Dictionary = {
	"spc:compactor": {"name": "SPC_COMPACTOR", "desc": "SPC_DESC_COMPACTOR"},
	"spc:twin_plasma": {"name": "SPC_TWIN_PLASMA", "desc": "SPC_DESC_TWIN_PLASMA"},
	"spc:bass_quake": {"name": "SPC_BASS_QUAKE", "desc": "SPC_DESC_BASS_QUAKE"},
	"spc:swarm_storm": {"name": "SPC_SWARM_STORM", "desc": "SPC_DESC_SWARM_STORM"},
	"spc:star_cannon": {"name": "SPC_STAR_CANNON", "desc": "SPC_DESC_STAR_CANNON"},
}
const TURNTABLE_RAD_PER_S: float = 0.55

signal car_confirmed(vehicle_id: String)
signal back_requested

var selected_car: String = VehicleRegistry.CRUSHER
var next_label_key: String = "GARAGE_NEXT"
var profile: ProfileStore = null

@onready var _safe: MarginContainer = $Safe
@onready var _back_btn: Button = $Safe/VBox/Header/BackBtn
@onready var _title_lbl: Label = $Safe/VBox/Header/TitleLabel
@onready var _dbg_btn: Button = $Safe/VBox/Header/DbgBtn
@onready var _garage_room: Node3D = $Safe/VBox/Body/LeftCol/ViewportFrame/SubViewportContainer/SubViewport/GarageRoom
@onready var _turntable: Node3D = $Safe/VBox/Body/LeftCol/ViewportFrame/SubViewportContainer/SubViewport/Turntable
@onready var _car_mount: Node3D = $Safe/VBox/Body/LeftCol/ViewportFrame/SubViewportContainer/SubViewport/Turntable/CarMount
@onready var _prev_car_btn: Button = $Safe/VBox/Body/LeftCol/CarouselRow/PrevCarBtn
@onready var _next_car_btn: Button = $Safe/VBox/Body/LeftCol/CarouselRow/NextCarBtn
@onready var _carousel_scroll: ScrollContainer = $Safe/VBox/Body/LeftCol/CarouselRow/CarouselScroll
@onready var _car_strip: HBoxContainer = $Safe/VBox/Body/LeftCol/CarouselRow/CarouselScroll/CarStrip
@onready var _car_name_lbl: Label = $Safe/VBox/Body/InfoCard/InfoBox/CarNameLabel
@onready var _stats_box: VBoxContainer = $Safe/VBox/Body/InfoCard/InfoBox/StatsBox
@onready var _special_title: Label = $Safe/VBox/Body/InfoCard/InfoBox/SpecialTitle
@onready var _special_desc: Label = $Safe/VBox/Body/InfoCard/InfoBox/SpecialDesc
@onready var _next_btn: Button = $Safe/VBox/Body/InfoCard/InfoBox/NextBtn

var _stat_rows: Dictionary = {}
var _car_cards: Dictionary = {}
var _preview_car: Node3D = null
var _drop_anim: GarageDropAnim = GarageDropAnim.new()
var _sfx_player: AudioStreamPlayer = null
var _back_wall_mat: StandardMaterial3D = null
var _last_spawned_id: String = ""


func _ready() -> void:
	_apply_safe_area()
	_sfx_player = AudioStreamPlayer.new()
	add_child(_sfx_player)
	_back_wall_mat = GarageDropAnim.build_room_walls(_garage_room)
	_build_stat_bars()
	_build_car_carousel()
	_back_btn.pressed.connect(func() -> void: back_requested.emit())
	_dbg_btn.pressed.connect(DebugOverlay.toggle)
	_prev_car_btn.pressed.connect(func() -> void: step_car(-1))
	_next_car_btn.pressed.connect(func() -> void: step_car(1))
	_next_btn.pressed.connect(_on_confirm)
	Tuning.tuning_changed.connect(_on_tuning_changed)
	var env_car: String = OS.get_environment("CARWARS_GARAGE_CAR").strip_edges().to_lower()
	if env_car in ROSTER:
		selected_car = env_car
	elif profile != null and profile.preferred_car in ROSTER:
		selected_car = profile.preferred_car
	select_car(selected_car)


func _exit_tree() -> void:
	if Tuning.tuning_changed.is_connected(_on_tuning_changed):
		Tuning.tuning_changed.disconnect(_on_tuning_changed)

func _process(delta: float) -> void:
	_turntable.rotate_y(TURNTABLE_RAD_PER_S * delta)
	_drop_anim.step(delta)


func set_profile(p: ProfileStore) -> void:
	profile = p
	if p != null and p.preferred_car in ROSTER:
		selected_car = p.preferred_car
		if is_node_ready():
			select_car(selected_car)


func select_car(id: String) -> void:
	var next_id: String = id if id in ROSTER else VehicleRegistry.CRUSHER
	var should_drop: bool = not _last_spawned_id.is_empty() and next_id != _last_spawned_id
	selected_car = next_id
	_spawn_preview(selected_car, should_drop)
	refresh_labels()
	call_deferred("_scroll_selected_into_view")


func step_car(delta: int) -> void:
	var idx: int = ROSTER.find(selected_car)
	if idx < 0:
		idx = 0
	var next_idx: int = posmod(idx + delta, ROSTER.size())
	select_car(str(ROSTER[next_idx]))


func _spawn_preview(id: String, drop_in: bool = false) -> void:
	if _preview_car != null and is_instance_valid(_preview_car):
		_car_mount.remove_child(_preview_car)
		_preview_car.free()
		_preview_car = null
	var car: ChassisPhysics = VehicleRegistry.instantiate(id, 0)
	car.freeze = true
	car.set_physics_process(false)
	car.set_process(false)
	_car_mount.add_child(car)
	var visual: Node = car.get_node_or_null("Visual")
	if visual != null:
		visual.set_process(false)
	var ride_h: float = float(visual.call("ride_height")) if (visual != null and visual.has_method("ride_height")) else 0.55
	var base_y: float = ride_h + 0.02
	car.position = Vector3(0.0, base_y, 0.0)
	car.rotation = Vector3(0.0, PI, 0.0)
	_preview_car = car
	_last_spawned_id = id
	if _back_wall_mat != null:
		_back_wall_mat.albedo_texture = load(ROSTER_DIR + "wall_%s.png" % id) as Texture2D
	var mass_kg: float = Tuning.get_float(VehicleRegistry.tuning_prefix(id) + "mass_kg")
	_drop_anim.bind(car, base_y, _turntable, mass_kg, drop_in, _sfx_player, id)


func _build_stat_bars() -> void:
	var specs: Array = [
		{"id": "hp", "key": "GARAGE_STAT_HP", "max": 180.0},
		{"id": "speed", "key": "GARAGE_STAT_SPEED", "max": 36.0},
		{"id": "handling", "key": "GARAGE_STAT_HANDLING", "max": 160.0},
		{"id": "weight", "key": "GARAGE_STAT_WEIGHT", "max": 2400.0},
	]
	for spec: Dictionary in specs:
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var lbl: Label = Label.new()
		lbl.custom_minimum_size = Vector2(150, 0)
		lbl.add_theme_font_size_override("font_size", 20)
		var bar: ProgressBar = ProgressBar.new()
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.custom_minimum_size = Vector2(0, 22)
		bar.max_value = float(spec["max"])
		bar.show_percentage = false
		var val: Label = Label.new()
		val.custom_minimum_size = Vector2(88, 0)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val.add_theme_font_size_override("font_size", 19)
		row.add_child(lbl)
		row.add_child(bar)
		row.add_child(val)
		_stats_box.add_child(row)
		_stat_rows[str(spec["id"])] = {"lbl": lbl, "key": str(spec["key"]), "bar": bar, "val": val}


func _build_car_carousel() -> void:
	var arrow_sb: StyleBoxFlat = _carousel_card_style(false)
	arrow_sb.border_color = Color(0.92, 0.56, 0.14, 0.85)
	for abtn: Button in [_prev_car_btn, _next_car_btn]:
		for st: String in ["normal", "hover", "pressed", "focus"]:
			abtn.add_theme_stylebox_override(st, arrow_sb)
	for id: String in ROSTER:
		var card: PanelContainer = PanelContainer.new()
		card.custom_minimum_size = Vector2(156, 136)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed \
					and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				select_car(id))
		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 4)
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var thumb: TextureRect = TextureRect.new()
		thumb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		thumb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thumb.texture = load(ROSTER_DIR + "thumb_%s.png" % id) as Texture2D
		var name_lbl: Label = Label.new()
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.add_theme_font_size_override("font_size", 17)
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(thumb)
		vbox.add_child(name_lbl)
		card.add_child(vbox)
		_car_strip.add_child(card)
		_car_cards[id] = {"panel": card, "lbl": name_lbl}


static func _carousel_card_style(selected: bool) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.18, 0.11, 0.07, 0.98) if selected else Color(0.10, 0.06, 0.05, 0.92)
	sb.border_color = Color(1.0, 0.56, 0.10, 1.0) if selected else Color(0.38, 0.25, 0.18, 0.75)
	sb.set_border_width_all(4 if selected else 2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 8.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	return sb


func _scroll_selected_into_view() -> void:
	if not is_node_ready() or not _car_cards.has(selected_car):
		return
	var card: Control = (_car_cards[selected_car] as Dictionary)["panel"] as Control
	var view_w: float = _carousel_scroll.size.x
	if view_w <= 0.0:
		return
	var target_x: float = card.position.x + card.size.x * 0.5 - view_w * 0.5
	var max_scroll: float = maxf(0.0, _car_strip.size.x - view_w)
	_carousel_scroll.scroll_horizontal = int(clampf(target_x, 0.0, max_scroll))


func refresh_labels() -> void:
	_title_lbl.text = tr("GARAGE_TITLE")
	_back_btn.text = tr("SETTINGS_BACK")
	_dbg_btn.text = tr("TITLE_DBG")
	_next_btn.text = tr(next_label_key)
	_car_name_lbl.text = tr(VehicleRegistry.name_key(selected_car)).to_upper()
	var pref: String = VehicleRegistry.tuning_prefix(selected_car)
	var hp: float = float(Tuning.get_int(pref + "max_hp"))
	var spd: float = Tuning.get_float(pref + "max_speed")
	var turn: float = Tuning.get_float(pref + "turn_speed")
	var mass: float = Tuning.get_float(pref + "mass_kg")
	_set_stat("hp", hp, "%d" % int(hp))
	_set_stat("speed", spd, "%.0f m/s" % spd)
	_set_stat("handling", turn, "%.0f°/s" % turn)
	_set_stat("weight", mass, "%.0f kg" % mass)
	var sp_id: String = VehicleRegistry.special_id(selected_car)
	var sp_info: Dictionary = SPECIAL_KEYS.get(sp_id, {})
	_special_title.text = tr("GARAGE_SPECIAL_PREFIX") % tr(str(sp_info.get("name", "HUD_SPECIAL")))
	_special_desc.text = tr(str(sp_info.get("desc", "")))
	for id: String in ROSTER:
		var entry: Dictionary = _car_cards[id] as Dictionary
		var is_sel: bool = (id == selected_car)
		var lbl: Label = entry["lbl"] as Label
		lbl.text = tr(VehicleRegistry.name_key(id))
		lbl.add_theme_color_override("font_color",
				Color(1.0, 0.84, 0.34, 1.0) if is_sel else Color(0.88, 0.80, 0.72, 0.85))
		(entry["panel"] as PanelContainer).add_theme_stylebox_override("panel", _carousel_card_style(is_sel))


func _set_stat(id: String, value: float, text: String) -> void:
	var row: Dictionary = _stat_rows[id] as Dictionary
	(row["lbl"] as Label).text = tr(str(row["key"]))
	(row["bar"] as ProgressBar).value = value
	(row["val"] as Label).text = text


func _on_confirm() -> void:
	if profile != null:
		profile.preferred_car = selected_car
		profile.save()
	car_confirmed.emit(selected_car)

func _on_tuning_changed(key: String, _val: Variant) -> void:
	if key.begins_with("vehicles.") and is_node_ready():
		refresh_labels()

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		refresh_labels()
	elif what == NOTIFICATION_RESIZED and is_node_ready():
		_apply_safe_area()
		call_deferred("_scroll_selected_into_view")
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
