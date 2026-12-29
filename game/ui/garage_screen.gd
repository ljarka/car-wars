## 3D Turntable Vehicle Garage (`ui:garage`, T-020, specs/game-design.md §1, §5).
## Displays all 5 roster cars + installed vehicle packs (T-027b; hidden with `include_packs =
## false`, e.g. in 2P until T-027c) on a rotating 3D pedestal in a SubViewport (P1 trim), a bottom
## thumbnail carousel (`GarageCarousel`), live stat bars from the active TuningConfig, Special name
## & description, `VEHICLE LIBRARY` (opens `VehicleLibraryScreen` on top) and `DELETE` for packs.
## Dragging over the 3D view turns the car; auto-spin resumes after release (`turntable_drag`, T-029).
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

signal car_confirmed(vehicle_id: String)
signal back_requested

var selected_car: String = VehicleRegistry.CRUSHER
var next_label_key: String = "GARAGE_NEXT"
var profile: ProfileStore = null
var include_packs: bool = true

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
var _carousel: GarageCarousel = null
var packs_ui: GaragePacksUi = null
var _preview_car: Node3D = null
var _drop_anim: GarageDropAnim = GarageDropAnim.new()
var turntable_drag: GarageTurntableDrag = null
var _sfx_player: AudioStreamPlayer = null
var _back_wall_mat: StandardMaterial3D = null
var _last_spawned_id: String = ""


func _ready() -> void:
	_apply_safe_area()
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.bus = AudioCatalog.SFX_BUS
	add_child(_sfx_player)
	_back_wall_mat = GarageDropAnim.build_room_walls(_garage_room)
	turntable_drag = GarageTurntableDrag.new(_turntable)
	var view: Control = $Safe/VBox/Body/LeftCol/ViewportFrame/SubViewportContainer
	view.gui_input.connect(func(e: InputEvent) -> void:
		if turntable_drag.handle(e):
			view.accept_event())
	_build_stat_bars()
	_carousel = GarageCarousel.new(_car_strip, _carousel_scroll)
	_style_arrows()
	packs_ui = GaragePacksUi.new(self, $Safe/VBox/Header, $Safe/VBox/Body/InfoCard/InfoBox, _next_btn)
	_carousel.build(car_ids(), select_car)
	_back_btn.pressed.connect(func() -> void: back_requested.emit())
	_dbg_btn.pressed.connect(DebugOverlay.toggle)
	_prev_car_btn.pressed.connect(func() -> void: step_car(-1))
	_next_car_btn.pressed.connect(func() -> void: step_car(1))
	_next_btn.pressed.connect(_on_confirm)
	Tuning.tuning_changed.connect(_on_tuning_changed)
	var env_car: String = OS.get_environment("CARWARS_GARAGE_CAR").strip_edges().to_lower()
	if env_car in ROSTER:
		selected_car = env_car
	elif profile != null and car_ids().has(profile.preferred_car):
		selected_car = profile.preferred_car
	select_car(selected_car)


func _exit_tree() -> void:
	if Tuning.tuning_changed.is_connected(_on_tuning_changed):
		Tuning.tuning_changed.disconnect(_on_tuning_changed)

func _process(delta: float) -> void:
	turntable_drag.step(delta)
	_drop_anim.step(delta)


func set_profile(p: ProfileStore) -> void:
	profile = p
	if p != null and car_ids().has(p.preferred_car):
		selected_car = p.preferred_car
		if is_node_ready():
			select_car(selected_car)


## Roster ids, then installed vehicle packs when `include_packs`.
func car_ids() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray(ROSTER)
	if include_packs:
		out.append_array(VehicleRegistry.pack_ids())
	return out


## Rebuilds the carousel after packs were installed / deleted (keeps the selection if it exists).
func reload_cars() -> void:
	_carousel.build(car_ids(), select_car)
	_last_spawned_id = ""
	select_car(selected_car)


func select_car(id: String) -> void:
	var next_id: String = id if car_ids().has(id) else VehicleRegistry.CRUSHER
	var should_drop: bool = not _last_spawned_id.is_empty() and next_id != _last_spawned_id
	selected_car = next_id
	_spawn_preview(selected_car, should_drop)
	refresh_labels()
	call_deferred("_scroll_selected_into_view")


func step_car(delta: int) -> void:
	var ids: PackedStringArray = car_ids()
	var idx: int = maxi(ids.find(selected_car), 0)
	select_car(ids[posmod(idx + delta, ids.size())])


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
		var shadow: ContactShadow = visual.get_node_or_null("BlobShadow") as ContactShadow
		if shadow != null:
			shadow.floor_node = _turntable
	var ride_h: float = float(visual.call("ride_height")) if (visual != null and visual.has_method("ride_height")) else 0.55
	var base_y: float = ride_h + 0.02
	car.position = Vector3(0.0, base_y, 0.0)
	car.rotation = Vector3(0.0, PI, 0.0)
	_preview_car = car
	_last_spawned_id = id
	if _back_wall_mat != null:
		_back_wall_mat.albedo_texture = load(ROSTER_DIR + "wall_%s.png" % VehicleRegistry.base_id(id)) as Texture2D
	var mass_kg: float = Tuning.get_float(VehicleRegistry.tuning_prefix(id) + "mass_kg")
	_drop_anim.bind(car, base_y, _turntable, mass_kg, drop_in, _sfx_player, VehicleRegistry.base_id(id))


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


func _style_arrows() -> void:
	var arrow_sb: StyleBoxFlat = GarageCarousel.card_style(false)
	arrow_sb.border_color = Color(0.92, 0.56, 0.14, 0.85)
	for abtn: Button in [_prev_car_btn, _next_car_btn]:
		for st: String in ["normal", "hover", "pressed", "focus"]:
			abtn.add_theme_stylebox_override(st, arrow_sb)


func _scroll_selected_into_view() -> void:
	if is_node_ready():
		_carousel.scroll_into_view(selected_car)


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
	_carousel.refresh(selected_car)
	packs_ui.refresh(selected_car, include_packs)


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
