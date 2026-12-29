## `ui:battle` (T-017a): hosts a Best-of-3 match on any `ArenaRegistry` arena with 2 cars
## (player + target/bot slot using the same driver API as `Sandbox`), `CombatRig`,
## `MatchController`, `BattleHud` and Pause.
## Public: `REF_ID`, `PLAYER_SLOT`, `TARGET_SLOT`, `arena_id`, `p1_vehicle`, `p2_vehicle`,
## `match_seed`, `auto_start`, `is_networked`, `spawn_points`, `arena`, `controller`, `camera`,
## `combat`, `match_controller`, `hud`, `configure(...)`, `get_car(slot)`,
## `bot_vehicles` (T-059, set before `add_child`: co-op, the bots in slots 2+), `local_slot`,
## `foe_hp_scale`, `quit_handler` (T-063), `is_coop()`, `car_count()`, `set_car_driver(slot, driver)`, `get_driver(slot)`, `boost_meter(slot)`, `set_paused(on)`.
class_name BattleScene
extends Node3D

const REF_ID: String = "ui:battle"
const PLAYER_SLOT: int = 0
const TARGET_SLOT: int = 1
const LABELS: PackedStringArray = ["P1", "P2", "B1", "B2"]
## Co-op: real time a wrecked player watches their own car before the camera joins the partner.
const SPECTATE_DELAY_MS: float = 2500.0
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
var bots: Array[BotBrain] = []
var bot_vehicles: PackedStringArray = PackedStringArray()
## The player on this phone: its camera, HUD and audio (2P Guest: 1).
var local_slot: int = PLAYER_SLOT
## T-063, set before `add_child`: HP multiplier of the solo rival; what Pause -> Quit does (else Title).
var foe_hp_scale: float = 1.0
var quit_handler: Callable = Callable()

var _cars: Array[ChassisPhysics] = []
var _drivers: Array[Object] = []
var _meters: Array[BoostMeter] = []
var _last_inputs: Array[PlayerInput] = []
var _audio: AudioDirector = null
var _auth: Node = null
var _wrecked_ms: float = -1.0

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
	arena = ArenaRegistry.instantiate(arena_id)
	add_child(arena)
	var layout: Dictionary = arena.get("layout") as Dictionary
	var vehicles: PackedStringArray = PackedStringArray([p1_vehicle, p2_vehicle])
	vehicles.append_array(bot_vehicles)
	spawn_points = Teams.spawn_points(ArenaBuilder.spawn_points(layout), vehicles.size())
	for slot: int in vehicles.size():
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
	camera.local_slot = local_slot
	add_child(camera)
	controller.look_dragged.connect(camera.orbit)
	_audio = AudioDirector.new()
	add_child(_audio)
	_audio.follow(_cars[PLAYER_SLOT], PLAYER_SLOT, _cars.size())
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
	combat.hulls[TARGET_SLOT].hp_scale = foe_hp_scale
	for slot: int in range(Teams.PLAYERS if is_coop() else TARGET_SLOT, _cars.size()):
		var bot := BotBrain.new()
		bot.setup(slot, _cars[PLAYER_SLOT], combat, ArenaBuilder.waypoints(layout),
				bot_difficulty, match_seed, auth)
		bots.append(bot)
		set_car_driver(slot, bot)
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
	var hits := HitFeedback.new()
	hits.name = "HitFeedback"
	hud.get_node("Root").add_child(hits)
	hits.setup(camera.camera, _cars, local_slot, auth)
	DebugOverlay.attach_input(controller)
	DebugOverlay.extra_snapshot = _debug_snapshot
	_connect_pause()
	DisplayServer.screen_set_keep_on(true)
	if auto_start and auth.is_authority:
		match_controller.start_match("battle_%s_%d" % [arena_id, match_seed])


func _exit_tree() -> void:
	for bot: BotBrain in bots:
		bot.teardown()
	get_tree().paused = false
	DisplayServer.screen_set_keep_on(false)
	DebugOverlay.extra_snapshot = Callable()


func is_coop() -> bool:
	return not bot_vehicles.is_empty()


func car_count() -> int:
	return _cars.size()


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
		_audio.follow(_cars[slot], slot, _cars.size())


func set_paused(on: bool) -> void:
	if match_controller != null:
		match_controller.set_paused(on, is_networked)
	_pause.show_panel(on)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree():
		set_paused(not _pause.is_panel_open())


func _process(_delta: float) -> void:
	if is_coop():
		_update_spectator()
	if hud == null or match_controller == null:
		return
	var clock: Label = hud.get_node_or_null("Root/Center/Timer") as Label
	if clock != null:
		var secs: int = ceili(match_controller.round_time_left_s)
		clock.text = "%d:%02d" % [secs / 60, secs % 60]


## Co-op: the camera of a wrecked player joins the partner until the next round.
func _update_spectator() -> void:
	var view: int = local_slot
	if combat.hulls[local_slot].is_alive():
		_wrecked_ms = -1.0
	elif _wrecked_ms < 0.0:
		_wrecked_ms = RealClock.now_ms()
	elif RealClock.now_ms() - _wrecked_ms >= SPECTATE_DELAY_MS:
		view = Teams.ally_slot(local_slot, _cars.size())
		if not combat.hulls[view].is_alive():
			return  # nobody left to follow: hold the last view
	if camera.target != _cars[view]:
		camera.target = _cars[view]
		camera.snap()


func _physics_process(delta: float) -> void:
	var frozen: bool = match_controller != null and match_controller.is_cars_frozen()
	for slot: int in _cars.size():
		var car: ChassisPhysics = _cars[slot]
		var driver: Object = _drivers[slot]
		# The Host session runs both players' boost and the Guest's car: never step them twice.
		var net_player: bool = is_networked and _auth.is_authority and slot < Teams.PLAYERS
		if net_player and driver == null and not frozen:
			continue
		var inp: PlayerInput = driver.call("next_input", car, delta) as PlayerInput \
				if (driver != null and not frozen) else PlayerInput.new()
		var alive: bool = combat.hulls[slot].is_alive()
		if not alive:
			inp = inp.parked()
		var prev: PlayerInput = _last_inputs[slot]
		var meter: BoostMeter = _meters[slot]
		if not net_player:
			meter.tick(delta, car.drifting)
		if not frozen and alive and prev != null and _auth.is_authority:
			for _i: int in inp.boost_presses_since(prev):
				if meter.try_activate():
					_auth.emit(&"boost_activated", {"player_slot": slot})
				else:
					_auth.emit(&"boost_denied", {"player_slot": slot})
		car.boosting = meter.is_active()
		car.set_input(inp)
		if not frozen and alive:
			combat.step_slot(slot, inp, prev, delta)
		_last_inputs[slot] = inp
	if controller != null and not _cars.is_empty():
		controller.observe_motion(_cars[local_slot].forward_speed(), delta)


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
		if quit_handler.is_valid():
			quit_handler.call()
		else:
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
		"mode": ("2P COOP" if is_coop() else "2P") if is_networked else "SOLO", "players": players,
	}
