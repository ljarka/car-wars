## 3D Turntable Vehicle Garage (`ui:garage`, T-020, specs/game-design.md §1, §5).
## Displays all 4 roster cars on a rotating 3D pedestal in a SubViewport (P1 trim), live stat
## bars from the active TuningConfig, Special name & description, and a `TUNE` button.
class_name GarageScreen
extends Control

const REF_ID: String = "ui:garage"

const ROSTER: Array = [
	VehicleRegistry.CRUSHER,
	VehicleRegistry.INTERCEPTOR,
	VehicleRegistry.BRUISER,
	VehicleRegistry.VIPER,
]
const SPECIAL_KEYS: Dictionary = {
	"spc:compactor": {"name": "SPC_COMPACTOR", "desc": "SPC_DESC_COMPACTOR"},
	"spc:twin_plasma": {"name": "SPC_TWIN_PLASMA", "desc": "SPC_DESC_TWIN_PLASMA"},
	"spc:bass_quake": {"name": "SPC_BASS_QUAKE", "desc": "SPC_DESC_BASS_QUAKE"},
	"spc:swarm_storm": {"name": "SPC_SWARM_STORM", "desc": "SPC_DESC_SWARM_STORM"},
}
const TURNTABLE_RAD_PER_S: float = 0.55

signal car_confirmed(vehicle_id: String)
signal back_requested

var selected_car: String = VehicleRegistry.CRUSHER
var profile: ProfileStore = null

@onready var _safe: MarginContainer = $Safe
@onready var _back_btn: Button = $Safe/VBox/Header/BackBtn
@onready var _title_lbl: Label = $Safe/VBox/Header/TitleLabel
@onready var _tune_btn: Button = $Safe/VBox/Header/TuneBtn
@onready var _turntable: Node3D = $Safe/VBox/Body/ViewportFrame/SubViewportContainer/SubViewport/Turntable
@onready var _car_mount: Node3D = $Safe/VBox/Body/ViewportFrame/SubViewportContainer/SubViewport/Turntable/CarMount
@onready var _car_name_lbl: Label = $Safe/VBox/Body/InfoCard/InfoBox/CarNameLabel
@onready var _stats_box: VBoxContainer = $Safe/VBox/Body/InfoCard/InfoBox/StatsBox
@onready var _special_title: Label = $Safe/VBox/Body/InfoCard/InfoBox/SpecialTitle
@onready var _special_desc: Label = $Safe/VBox/Body/InfoCard/InfoBox/SpecialDesc
@onready var _chips_row: HBoxContainer = $Safe/VBox/Body/InfoCard/InfoBox/CarChips
@onready var _next_btn: Button = $Safe/VBox/Body/InfoCard/InfoBox/NextBtn

var _stat_rows: Dictionary = {}
var _chip_btns: Dictionary = {}
var _preview_car: Node3D = null


func _ready() -> void:
	_apply_safe_area()
	_build_stat_bars()
	_build_car_chips()
	_back_btn.pressed.connect(func() -> void: back_requested.emit())
	_tune_btn.pressed.connect(TuningPanel.open)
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


func set_profile(p: ProfileStore) -> void:
	profile = p
	if p != null and p.preferred_car in ROSTER:
		selected_car = p.preferred_car
		if is_node_ready():
			select_car(selected_car)


func select_car(id: String) -> void:
	selected_car = id if id in ROSTER else VehicleRegistry.CRUSHER
	_spawn_preview(selected_car)
	refresh_labels()


func _spawn_preview(id: String) -> void:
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
	var ride_h: float = float(visual.call("ride_height")) if (visual != null and visual.has_method("ride_height")) else 0.55
	car.position = Vector3(0.0, ride_h + 0.28, 0.0)
	car.rotation = Vector3(0.0, PI, 0.0)
	_preview_car = car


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


func _build_car_chips() -> void:
	for id: String in ROSTER:
		var btn: Button = Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 56)
		btn.add_theme_font_size_override("font_size", 18)
		btn.pressed.connect(func() -> void: select_car(id))
		_chips_row.add_child(btn)
		_chip_btns[id] = btn


func refresh_labels() -> void:
	_title_lbl.text = tr("GARAGE_TITLE")
	_back_btn.text = tr("SETTINGS_BACK")
	_tune_btn.text = tr("TITLE_TUNE")
	_next_btn.text = tr("GARAGE_NEXT")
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
		var btn: Button = _chip_btns[id] as Button
		btn.text = tr(VehicleRegistry.name_key(id))
		btn.disabled = (id == selected_car)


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
