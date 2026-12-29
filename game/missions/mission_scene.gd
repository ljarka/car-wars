## `ui:missions` (T-054): Mission Mode host — one player car on an arena (Warsaw first), no bot,
## no `MatchController`, no weapon crates (only `boost` / `drone` pads). Wires `MissionDirector`
## (logic), `MissionMarkers` (3D) and `MissionHud` (2D); forwards `Authority.sim_event` to the
## director; moves the car on `reset_requested`; a wrecked car restarts the attempt.
## Public: `REF_ID`, `PAD_KINDS`, `arena_id`, `vehicle_id`, `profile`, `auto_start`, `arena`,
## `controller`, `camera`, `combat`, `director`, `markers`, `hud`, signal `quit_requested`,
## `configure(arena_id, vehicle_id, profile)`, `get_car(slot)`, `boost_meter(slot)`, `set_paused(on)`.
class_name MissionScene
extends Node3D

signal quit_requested

const REF_ID: String = "ui:missions"
const PAD_KINDS: PackedStringArray = ["boost", "drone"]

@export var arena_id: String = ArenaRegistry.EDUCATION_TOWN
@export var vehicle_id: String = VehicleRegistry.PROTOTYPE
@export var auto_start: bool = true

var profile: ProfileStore = null
var arena: Node3D = null
var controller: PlayerInputController = null
var camera: ChaseCamera = null
var combat: CombatRig = null
var director: MissionDirector = null
var markers: MissionMarkers = null
var hud: MissionHud = null

var _car: ChassisPhysics = null
var _meter: BoostMeter = null
var _driver: LocalInputDriver = null
var _last_input: PlayerInput = null
var _spawn: Transform3D = Transform3D.IDENTITY
var _target: Node3D = null
var _audio: AudioDirector = null
var _ring_sfx: AudioStreamPlayer = null
var _last_ring_count: int = 0
var _paint_picker: MissionPaintPicker = null
var _last_stage: int = -1

@onready var _pause: PauseMenu = $Pause


func configure(p_arena_id: String, p_vehicle_id: String, p_profile: ProfileStore) -> void:
	arena_id = p_arena_id
	vehicle_id = p_vehicle_id
	profile = p_profile


func _ready() -> void:
	Authority.begin_match("missions_%s_%d" % [arena_id, Time.get_ticks_msec()])
	arena = ArenaRegistry.instantiate(arena_id)
	add_child(arena)
	var layout: Dictionary = arena.get("layout") as Dictionary
	_spawn = ArenaBuilder.spawn_points(layout)[0]
	_car = VehicleRegistry.instantiate(vehicle_id, 0)
	_car.name = "CarP1"
	_car.transform = _spawn
	add_child(_car)
	_meter = BoostMeter.new(Tuning.config)
	controller = PlayerInputController.new()
	controller.name = "PlayerInput"
	add_child(controller)
	_driver = LocalInputDriver.new(controller)
	camera = ChaseCamera.new()
	camera.target = _car
	add_child(camera)
	controller.look_dragged.connect(camera.orbit)
	_audio = AudioDirector.new()
	add_child(_audio)
	_audio.follow(_car, 0)
	_ring_sfx = AudioStreamPlayer.new()
	_ring_sfx.bus = AudioCatalog.SFX_BUS
	_ring_sfx.stream = AudioCatalog.load_stream(AudioCatalog.PICKUP_CRATE)
	add_child(_ring_sfx)
	_car.landed.connect(func(v: float) -> void:
		camera.add_trauma(clampf((v - 3.2) / 11.0, 0.22, 0.72))
		HapticsDirector.play(&"landing_thud"))
	combat = CombatRig.new()
	combat.name = "CombatRig"
	add_child(combat)
	combat.setup([_car] as Array[ChassisPhysics], [_meter] as Array[BoostMeter], _pads(layout),
			Time.get_ticks_msec() & 0xFFFF, Authority, ArenaBuilder.prop_specs(layout))
	combat.set_spawn_points([_spawn] as Array[Transform3D])
	markers = MissionMarkers.new()
	markers.name = "MissionMarkers"
	add_child(markers)
	_target = Node3D.new()
	_target.name = "MissionTarget"
	add_child(_target)
	hud = MissionHud.new()
	add_child(hud)
	hud.bind(self)
	var picker_layer := CanvasLayer.new()
	picker_layer.layer = 12
	add_child(picker_layer)
	_paint_picker = MissionPaintPicker.new()
	picker_layer.add_child(_paint_picker)
	_paint_picker.color_picked.connect(_on_paint_color_picked)
	_wire_director()
	_connect_pause()
	DisplayServer.screen_set_keep_on(true)
	if auto_start:
		director.show_mission(0)


func _exit_tree() -> void:
	if Authority.sim_event.is_connected(_on_sim_event):
		Authority.sim_event.disconnect(_on_sim_event)
	get_tree().paused = false
	DisplayServer.screen_set_keep_on(false)


func get_car(_slot: int) -> ChassisPhysics:
	return _car


func boost_meter(_slot: int) -> BoostMeter:
	return _meter


func set_paused(on: bool) -> void:
	get_tree().paused = on
	_pause.show_panel(on)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree():
		set_paused(not _pause.is_panel_open())


func _physics_process(delta: float) -> void:
	if _car == null:
		return
	var driving: bool = director != null and (
			director.phase == MissionDirector.Phase.RUNNING or director.phase == MissionDirector.Phase.RESULT) \
			and (_paint_picker == null or not _paint_picker.visible)
	var inp: PlayerInput = _driver.next_input(_car, delta) if driving else PlayerInput.new()
	_meter.tick(delta, _car.drifting)
	if driving and _last_input != null:
		for _i: int in inp.boost_presses_since(_last_input):
			if _meter.try_activate():
				Authority.emit(&"boost_activated", {"player_slot": 0})
	_car.boosting = _meter.is_active()
	_car.set_input(inp)
	combat.step_slot(0, inp, _last_input, delta)
	_last_input = inp
	controller.observe_motion(_car.forward_speed(), delta)
	if driving:
		if director.phase == MissionDirector.Phase.RUNNING and not combat.hulls[0].is_alive():
			director.restart_attempt()
		else:
			director.tick(_car.global_position, delta)


## Layout pads without weapon crates (owner: no other crates in Mission Mode).
func _pads(layout: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for spec: Dictionary in ArenaBuilder.pad_specs(layout):
		if PAD_KINDS.has(str(spec["kind"])):
			out.append(spec)
	return out


func _wire_director() -> void:
	director = MissionDirector.new()
	director.name = "MissionDirector"
	add_child(director)
	director.setup(MissionCatalog.load_missions(arena_id), profile, _spawn, Time.get_ticks_msec())
	Authority.sim_event.connect(_on_sim_event)
	director.mission_shown.connect(func(i: int, total: int, text: String) -> void:
		markers.clear()
		hud.set_target(null)
		hud.show_intro(i, total, text))
	director.goal_started.connect(func(goal: MissionGoal) -> void:
		_last_ring_count = 0
		_last_stage = goal.stage
		if _paint_picker != null:
			_paint_picker.close()
		get_tree().call_group(&"education_skittles", &"reset_pin")
		MissionPaintPicker.sync_world(get_tree(), goal)
		markers.build(goal)
		_refresh_target(goal)
		hud.show_running(goal))
	director.progress_changed.connect(func(goal: MissionGoal) -> void:
		markers.update_progress(goal)
		if goal.kind == "fly_rings":
			if goal.count > _last_ring_count and _ring_sfx != null:
				_ring_sfx.pitch_scale = 0.92 + float(goal.count) * 0.12
				_ring_sfx.play()
			_last_ring_count = goal.count
			_refresh_target(goal)
		elif goal.kind == "paint_shop":
			_on_paint_shop_progress(goal)
		hud.update_progress(goal))
	director.result_shown.connect(func(info: Dictionary) -> void:
		markers.show_answer(director.goal)
		hud.set_target(null)
		hud.show_result(info))
	director.summary_shown.connect(hud.show_summary)
	director.reset_requested.connect(_reset_to)
	hud.go_pressed.connect(director.go)
	hud.done_pressed.connect(director.press_done)
	hud.retry_pressed.connect(director.retry)
	hud.next_pressed.connect(director.next)
	hud.back_pressed.connect(func() -> void: quit_requested.emit())


func _refresh_target(goal: MissionGoal) -> void:
	var layout_d: Dictionary = arena.get("layout") as Dictionary if arena != null else {}
	var t_pos: Variant = _goal_waypoint(goal, layout_d)
	var zone_pts: Array[Vector3] = []
	for z: Dictionary in goal.zones:
		zone_pts.append(z["pos"] as Vector3)
	if t_pos is Vector3:
		_target.global_position = t_pos as Vector3
		hud.set_target(_target, zone_pts)
	else:
		hud.set_target(null)


func _goal_waypoint(goal: MissionGoal, layout: Dictionary) -> Variant:
	if not goal.zones.is_empty():
		return markers.target_position()
	if goal.spec.has("pos"):
		return MissionGoal._vec3(goal.spec["pos"])
	if goal.kind == "knock_count":
		var want: String = str(goal.spec.get("prop_kind", ""))
		var sum := Vector3.ZERO
		var count: int = 0
		for spec: Dictionary in ArenaBuilder.prop_specs(layout):
			if want.is_empty() or str(spec.get("kind", "")) == want:
				sum += spec["pos"] as Vector3
				count += 1
		if count > 0:
			return sum / float(count)
	if goal.kind == "pickup":
		var want_pad: String = str(goal.spec.get("pickup_kind", ""))
		for pad: Dictionary in _pads(layout):
			if want_pad.is_empty() or str(pad.get("kind", "")) == want_pad:
				return pad["pos"] as Vector3
	return null


func _on_sim_event(kind: StringName, data: Dictionary) -> void:
	director.on_sim_event(kind, data)


func _on_paint_shop_progress(goal: MissionGoal) -> void:
	MissionPaintPicker.sync_world(get_tree(), goal)
	_refresh_target(goal)
	if _ring_sfx != null and (goal.count > _last_ring_count or goal.stage != _last_stage):
		_ring_sfx.pitch_scale = 1.0 + clampf(float(goal.count) / maxf(float(goal.price), 1.0), 0.0, 1.0) * 0.4
		_ring_sfx.play()
	_last_ring_count = goal.count
	if goal.stage != _last_stage:
		_last_stage = goal.stage
		var msg: String = MissionPaintPicker.stage_text(goal)
		if not msg.is_empty():
			hud.set_task_text(msg)
		elif goal.stage == MissionGoal.STAGE_PICK_COLOR and _paint_picker != null:
			_paint_picker.open()


func _on_paint_color_picked(color: Color) -> void:
	MissionPaintPicker.apply_paint(_car, color)
	if _ring_sfx != null:
		_ring_sfx.pitch_scale = 1.35
		_ring_sfx.play()
	director.pick_color()


func _reset_to(spawn: Transform3D) -> void:
	MatchRoundReset.reset_entities([_car] as Array[ChassisPhysics], [spawn] as Array[Transform3D],
			[_meter] as Array[BoostMeter], combat, true, controller, camera)


func _connect_pause() -> void:
	_pause.pause_requested.connect(func() -> void: set_paused(true))
	_pause.resume_requested.connect(func() -> void: set_paused(false))
	_pause.debug_requested.connect(DebugOverlay.toggle)
	_pause.tune_requested.connect(TuningPanel.open)
	_pause.recenter_requested.connect(func() -> void:
		controller.calibrate()
		set_paused(false))
	_pause.quit_requested.connect(func() -> void:
		set_paused(false)
		quit_requested.emit())
