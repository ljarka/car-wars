## `ui:battle` (T-017a): hosts a Best-of-3 match on any `ArenaRegistry` arena with 2 cars
## (player + target/bot slot using the same driver API as `Sandbox`), `CombatRig`,
## `MatchController`, `hud_sample` (`mini_hud`; full Battle HUD in T-017b) and Pause.
## Public: `REF_ID`, `PLAYER_SLOT`, `TARGET_SLOT`, `arena_id`, `p1_vehicle`, `p2_vehicle`,
## `match_seed`, `auto_start`, `is_networked`, `spawn_points`, `arena`, `controller`, `camera`,
## `combat`, `match_controller`, `hud`, `configure(...)`, `get_car(slot)`,
## `set_car_driver(slot, driver)`, `get_driver(slot)`, `boost_meter(slot)`, `set_paused(on)`.
class_name BattleScene
extends Node3D

const REF_ID: String = "ui:battle"
const PLAYER_SLOT: int = 0
const TARGET_SLOT: int = 1
const LABELS: PackedStringArray = ["P1", "P2"]
const HUD_SCENE: String = "res://ui/hud/battle_hud.tscn"

@export var arena_id: String = ArenaRegistry.DESERT_CANYON
@export var p1_vehicle: String = VehicleRegistry.PROTOTYPE
@export var p2_vehicle: String = VehicleRegistry.CRUSHER
@export var match_seed: int = 1
@export var auto_start: bool = true
@export var bot_difficulty: BotBrain.Difficulty = BotBrain.Difficulty.NORMAL

var is_networked: bool = false
var spawn_points: Array[Transform3D] = []
var arena: Node3D = null
var controller: PlayerInputController = null
var camera: ChaseCamera = null
var combat: CombatRig = null
var match_controller: MatchController = null
var hud: Node = null
var bot: BotBrain = null

var _cars: Array[ChassisPhysics] = []
var _drivers: Array[Object] = []
var _meters: Array[BoostMeter] = []
var _last_inputs: Array[PlayerInput] = []
var _audio: AudioDirector = null
var _auth: Node = null

@onready var _pause: PauseMenu = $Pause


## Optional pre-tree setup (call before `add_child` to pick arena, roster cars and seed).
func configure(p_arena_id: String, p_p1: String = VehicleRegistry.PROTOTYPE,
		p_p2: String = VehicleRegistry.CRUSHER, p_seed: int = 1,
		p_auto_start: bool = true, authority: Node = null) -> void:
	arena_id = p_arena_id
	p1_vehicle = p_p1
	p2_vehicle = p_p2
	match_seed = p_seed
	auto_start = p_auto_start
	_auth = authority


func _ready() -> void:
	var auth: Node = _auth if _auth != null else Authority
	_auth = auth
	arena = (load(ArenaRegistry.scene_path(arena_id)) as PackedScene).instantiate() as Node3D
	add_child(arena)
	var layout: Dictionary = arena.get("layout") as Dictionary
	spawn_points = ArenaBuilder.spawn_points(layout)
	var vehicles: PackedStringArray = PackedStringArray([p1_vehicle, p2_vehicle])
	for slot: int in mini(spawn_points.size(), 2):
		var car: ChassisPhysics = VehicleRegistry.instantiate(vehicles[slot], slot)
		car.name = "Car%s" % LABELS[slot]
		car.transform = spawn_points[slot]
		add_child(car)
		_cars.append(car)
		_drivers.append(null)
		_meters.append(BoostMeter.new(Tuning.config))
		_last_inputs.append(null)
	controller = PlayerInputController.new()
	controller.name = "PlayerInput"
	add_child(controller)
	set_car_driver(PLAYER_SLOT, LocalInputDriver.new(controller))
	camera = ChaseCamera.new()
	camera.target = _cars[PLAYER_SLOT]
	add_child(camera)
	controller.look_dragged.connect(camera.orbit)
	_audio = AudioDirector.new()
	add_child(_audio)
	_audio.follow(_cars[PLAYER_SLOT], PLAYER_SLOT)
	for car: ChassisPhysics in _cars:
		car.landed.connect(func(v: float) -> void:
			if car == camera.target:
				camera.add_trauma(clampf((v - 3.2) / 11.0, 0.22, 0.72))
				HapticsDirector.play(&"landing_thud"))
		car.impact_detected.connect(func(v: float) -> void:
			if car == camera.target:
				camera.add_trauma(clampf((v - 4.0) / 18.0, 0.14, 0.55)))
	combat = CombatRig.new()
	combat.name = "CombatRig"
	add_child(combat)
	combat.setup(_cars, _meters, ArenaBuilder.pad_specs(layout), match_seed, auth,
			ArenaBuilder.prop_specs(layout))
	combat.set_spawn_points(spawn_points)
	bot = BotBrain.new()
	bot.setup(TARGET_SLOT, _cars[PLAYER_SLOT], combat, ArenaBuilder.waypoints(layout),
			bot_difficulty, match_seed, auth)
	set_car_driver(TARGET_SLOT, bot)
	if arena.has_method(&"setup_hazards"):
		arena.call(&"setup_hazards", _cars, combat.hulls, spawn_points, auth)
	match_controller = MatchController.new()
	match_controller.name = "MatchController"
	add_child(match_controller)
	match_controller.setup(_cars, combat, _meters, spawn_points, controller, camera, auth)
	match_controller.round_ended.connect(_on_round_ended)
	match_controller.countdown_tick.connect(_audio.play_countdown_tick)
	hud = (load(HUD_SCENE) as PackedScene).instantiate()
	add_child(hud)
	hud.call("bind", self)
	DebugOverlay.attach_input(controller)
	DebugOverlay.extra_snapshot = _debug_snapshot
	_connect_pause()
	DisplayServer.screen_set_keep_on(true)
	if auto_start and auth.is_authority:
		match_controller.start_match("battle_%s_%d" % [arena_id, match_seed])


func _exit_tree() -> void:
	if bot != null:
		bot.teardown()
	get_tree().paused = false
	DisplayServer.screen_set_keep_on(false)
	DebugOverlay.extra_snapshot = Callable()


func get_car(slot: int) -> ChassisPhysics:
	return _cars[slot]


func get_driver(slot: int) -> Object:
	return _drivers[slot]


func set_car_driver(slot: int, driver: Object) -> void:
	_drivers[slot] = driver


func boost_meter(slot: int) -> BoostMeter:
	return _meters[slot]


## T-023: the Guest's engine audio follows its own car (slot 1), not the Host's.
func follow_audio(slot: int) -> void:
	if _audio != null and slot >= 0 and slot < _cars.size():
		_audio.follow(_cars[slot], slot)


func set_paused(on: bool) -> void:
	if match_controller != null:
		match_controller.set_paused(on, is_networked)
	_pause.show_panel(on)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree():
		set_paused(not _pause.is_panel_open())


func _process(_delta: float) -> void:
	if hud == null or match_controller == null:
		return
	var clock: Label = hud.get_node_or_null("Root/Center/Timer") as Label
	if clock != null:
		var secs: int = ceili(match_controller.round_time_left_s)
		clock.text = "%d:%02d" % [secs / 60, secs % 60]


func _physics_process(delta: float) -> void:
	var frozen: bool = match_controller != null and match_controller.is_cars_frozen()
	for slot: int in _cars.size():
		var car: ChassisPhysics = _cars[slot]
		var driver: Object = _drivers[slot]
		var inp: PlayerInput = driver.call("next_input", car, delta) as PlayerInput \
				if (driver != null and not frozen) else PlayerInput.new()
		var prev: PlayerInput = _last_inputs[slot]
		var meter: BoostMeter = _meters[slot]
		meter.tick(delta, car.drifting)
		if not frozen and prev != null and _auth.is_authority:
			for _i: int in inp.boost_presses_since(prev):
				if meter.try_activate():
					_auth.emit(&"boost_activated", {"player_slot": slot})
				else:
					_auth.emit(&"boost_denied", {"player_slot": slot})
		car.boosting = meter.is_active()
		car.set_input(inp)
		if combat != null and not frozen:
			combat.step_slot(slot, inp, prev, delta)
		_last_inputs[slot] = inp
	if controller != null and not _cars.is_empty():
		controller.observe_motion(_cars[PLAYER_SLOT].forward_speed(), delta)


func _on_round_ended(_winner: int, host_w: int, guest_w: int, _over: bool) -> void:
	if hud == null:
		return
	var pips: Label = hud.get_node_or_null("Root/Center/Pips") as Label
	if pips != null:
		pips.text = "%d - %d" % [host_w, guest_w]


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
		SceneRouter.call_deferred("goto_title"))


func _debug_snapshot() -> Dictionary:
	var players: Array = []
	for slot: int in _cars.size():
		var car: ChassisPhysics = _cars[slot]
		var p: Vector3 = car.global_position
		players.append({
			"label": LABELS[slot], "veh": VehicleRegistry.ref_id(car.vehicle_id),
			"details": "pos=(%.1f, %.1f, %.1f) hp=%d/%d" % [
				p.x, p.y, p.z, combat.hulls[slot].hp, combat.hulls[slot].max_hp],
		})
	return {
		"screen": REF_ID, "arena": ArenaRegistry.ref_id(arena_id),
		"round": "%d (%d-%d)" % [match_controller.round_index + 1,
				match_controller.host_wins, match_controller.guest_wins],
		"mode": "2P" if is_networked else "SOLO", "players": players,
	}
