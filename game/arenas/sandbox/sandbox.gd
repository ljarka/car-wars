## `arena:sandbox` (T-007a/T-010) — flat arena with walls, ramps, pillars, pickup pads, player car
## (chase cam, local input, DBG overlay, Pause, CombatRig, live HUD) and target car (`DummyDriver`).
## Cars come from `VehicleRegistry` via `SandboxVehicles` (T-013: player may drive the Crusher).
## Public API: `REF_ID`, `PLAYER_SLOT`, `TARGET_SLOT`, `spawn_points`, `get_car(slot)`,
## `set_car_driver(slot, driver)`, `get_driver(slot)`, `boost_meter(slot)`, `controller`, `camera`,
## `combat`, `hud`, `reset_cars()`, `set_paused(on)`, `explode_ahead()`.
class_name Sandbox
extends Node3D

const REF_ID: String = "arena:sandbox"
const LAYOUT: String = "res://arenas/sandbox/layout.json"
const PLAYER_SLOT: int = 0
const TARGET_SLOT: int = 1
const LABELS: PackedStringArray = ["P1", "P2"]
## `GyroProcessor` ignores gravity vectors shorter than this (no sensor); same threshold here.
const MIN_GRAVITY: float = 0.1
const HUD_SAMPLE: String = "res://ui/hud/battle_hud.tscn"
## Sandbox-bar explosion demo: this far ahead of the player car, on the ground.
const EXPLOSION_AHEAD_M: float = 11.0
const NET_SPIKE_SCENE: String = "res://ui/net_spike.tscn"

enum NetMode { SOLO, HOST, GUEST }

var spawn_points: Array[Transform3D] = []
var controller: PlayerInputController
var camera: ChaseCamera
var combat: CombatRig = null
var hud: Node = null
var net_mode: NetMode = NetMode.SOLO

var _cars: Array[ChassisPhysics] = []
var _drivers: Array[Object] = []
var _meters: Array[BoostMeter] = []
var _last_inputs: Array[PlayerInput] = []
var _calibrated: bool = false
var _settle_ref_deg: float = INF
var _settle_since_ms: float = 0.0
var _audio: AudioDirector
var _target_driver: DummyDriver = DummyDriver.new(DummyDriver.Mode.CIRCLE)

@onready var _pause: SandboxPause = $Pause


func _ready() -> void:
	_load_spawns()
	for slot: int in spawn_points.size():
		var car: ChassisPhysics = VehicleRegistry.instantiate(SandboxVehicles.vehicle_id(slot), slot)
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
	set_car_driver(TARGET_SLOT, _target_driver)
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
	Authority.local_slot = PLAYER_SLOT
	DebugOverlay.attach_input(controller)
	DebugOverlay.extra_snapshot = _debug_snapshot
	_connect_pause()
	Tuning.register_sandbox_action("refill_boost", "TUNE_ACT_REFILL_BOOST", _refill_boost)
	Tuning.register_sandbox_action("cycle_weapon", "TUNE_ACT_CYCLE_WEAPON",
			func() -> void: combat.cycle_weapon(PLAYER_SLOT))
	Tuning.register_sandbox_action("dummy_mode", "TUNE_ACT_DUMMY", _cycle_target_mode)
	Tuning.register_sandbox_action("explode_barrel", "TUNE_ACT_EXPLODE", explode_ahead)
	Tuning.register_sandbox_action("hit_target", "TUNE_ACT_HIT_TARGET", _hit_target)
	combat = CombatRig.new()
	combat.name = "CombatRig"
	add_child(combat)
	combat.setup(_cars, _meters, CombatRig.SANDBOX_PADS)
	combat.set_spawn_points(spawn_points)
	SandboxVehicles.attach(self)
	hud = (load(HUD_SAMPLE) as PackedScene).instantiate()
	add_child(hud)
	hud.call("bind", self)
	_lock_orientation(true)
	DisplayServer.screen_set_keep_on(true)


func _exit_tree() -> void:
	get_tree().paused = false
	_lock_orientation(false)
	DisplayServer.screen_set_keep_on(false)
	DebugOverlay.extra_snapshot = Callable()
	Tuning.unregister_sandbox_action("refill_boost")
	Tuning.unregister_sandbox_action("cycle_weapon")
	Tuning.unregister_sandbox_action("dummy_mode")
	Tuning.unregister_sandbox_action("explode_barrel")
	Tuning.unregister_sandbox_action("hit_target")
	SandboxVehicles.detach()


func get_car(slot: int) -> ChassisPhysics:
	return _cars[slot]


func get_driver(slot: int) -> Object:
	return _drivers[slot]


func set_car_driver(slot: int, driver: Object) -> void:
	_drivers[slot] = driver
	_last_inputs[slot] = null  # resync one-shot counters with the new driver


func boost_meter(slot: int) -> BoostMeter:
	return _meters[slot]


## Back to the layout spawns, at rest, with fresh boost meters.
func reset_cars() -> void:
	for slot: int in _cars.size():
		var state: CarState = CarState.from_transform(spawn_points[slot], Vector3.ZERO, Vector3.ZERO)
		_cars[slot].queue_correction(state, 1.0)
		_cars[slot].boosting = false
		_meters[slot].reset_round()
	if combat != null and Authority.is_authority:
		combat.reset_round()
	controller.slider.reset()
	controller.stick.reset()
	camera.snap()


func set_paused(on: bool) -> void:
	get_tree().paused = on
	_pause.show_panel(on)
	_lock_orientation(not on)


func follow_audio_slot(slot: int) -> void:
	if _audio != null and slot >= 0 and slot < _cars.size():
		_audio.follow(_cars[slot], slot)


func _physics_process(delta: float) -> void:
	if net_mode == NetMode.GUEST:
		return
	for slot: int in _cars.size():
		if net_mode == NetMode.HOST and slot != PLAYER_SLOT:
			continue
		var car: ChassisPhysics = _cars[slot]
		var alive: bool = combat == null or slot >= combat.hulls.size() or combat.hulls[slot].is_alive()
		var input: PlayerInput = _drivers[slot].call("next_input", car, delta) \
			if alive and _drivers[slot] != null else PlayerInput.new()
		var prev: PlayerInput = _last_inputs[slot]
		if alive: _update_boost(slot, car, input, delta)
		else: _last_inputs[slot] = input; car.boosting = false
		if combat != null: combat.step_slot(slot, input, prev, delta)
		car.set_input(input)


func _process(_delta: float) -> void:
	if not _calibrated and Tuning.get_bool("controls.tilt_enabled") and _grip_settled():
		controller.calibrate()
		_calibrated = true


## Auto neutral only from a plausible landscape grip held still for `auto_center_settle_ms`
## (real time): a portrait first sample, the emulator default or a fused gravity sensor still
## swinging into landscape would otherwise offset the neutral and pin the steering.
func _grip_settled() -> bool:
	var gyro: GyroProcessor = controller.gyro
	var roll: float = gyro.filtered_roll_deg
	var now: float = RealClock.now_ms()
	if gyro.raw_gravity.length() < MIN_GRAVITY \
			or absf(roll) > Tuning.get_float("controls.gyro_max_tilt_deg") \
			or absf(roll - _settle_ref_deg) > Tuning.get_float("controls.gyro_deadzone_deg"):
		_settle_ref_deg = roll
		_settle_since_ms = now
		return false
	return now - _settle_since_ms >= Tuning.get_float("controls.auto_center_settle_ms")


func _lock_orientation(locked: bool) -> void:
	OrientationLock.apply(locked)

func _cycle_screen_orientation() -> void:
	var next: int = (Tuning.get_int("controls.screen_orientation") + 1) % OrientationLock.Choice.size()
	Tuning.set_value("controls.screen_orientation", next)

func _on_tuning_changed(key: String, _value: Variant) -> void:
	if key == "controls.screen_orientation":
		_pause.set_screen_choice(Tuning.get_int(key))
		_lock_orientation(not get_tree().paused)
	elif key == "controls.tilt_enabled":
		_pause.set_tilt_enabled(Tuning.get_bool(key))

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree():
		set_paused(not get_tree().paused)


func _update_boost(slot: int, car: ChassisPhysics, input: PlayerInput, delta: float) -> void:
	var meter: BoostMeter = _meters[slot]
	meter.tick(delta, car.drifting)
	if _last_inputs[slot] != null and Authority.is_authority:
		for i: int in input.boost_presses_since(_last_inputs[slot]):
			if meter.try_activate():
				Authority.emit(&"boost_activated", {"player_slot": slot})
			else:
				Authority.emit(&"boost_denied", {"player_slot": slot})
	_last_inputs[slot] = input
	car.boosting = meter.is_active()


func _load_spawns() -> void:
	var json: JSON = JSON.new()
	if json.parse(FileAccess.get_file_as_string(LAYOUT)) != OK:
		push_error("Sandbox: invalid %s: %s" % [LAYOUT, json.get_error_message()])
		return
	var spawns: Array = (json.data as Dictionary).get("spawns", [])
	spawn_points.resize(spawns.size())
	for entry: Variant in spawns:
		var spawn: Dictionary = entry
		var p: Array = spawn["pos"]
		var basis: Basis = Basis(Vector3.UP, deg_to_rad(float(spawn["yaw_deg"])))
		spawn_points[int(spawn["slot"])] = Transform3D(basis, Vector3(p[0], p[1], p[2]))


func _connect_pause() -> void:
	_pause.pause_requested.connect(func() -> void: set_paused(true))
	_pause.resume_requested.connect(func() -> void: set_paused(false))
	_pause.debug_requested.connect(DebugOverlay.toggle)
	_pause.tune_requested.connect(TuningPanel.open)
	_pause.lan_requested.connect(func() -> void:
		set_paused(false)
		get_tree().change_scene_to_file(NET_SPIKE_SCENE))
	_pause.recenter_requested.connect(func() -> void:
		controller.calibrate()
		set_paused(false))
	_pause.reset_requested.connect(func() -> void:
		reset_cars()
		set_paused(false))
	_pause.target_mode_requested.connect(_cycle_target_mode)
	_pause.tilt_requested.connect(func() -> void:
		Tuning.set_value("controls.tilt_enabled", not Tuning.get_bool("controls.tilt_enabled")))
	_pause.set_tilt_enabled(Tuning.get_bool("controls.tilt_enabled"))
	_pause.screen_requested.connect(_cycle_screen_orientation)
	_pause.set_screen_choice(Tuning.get_int("controls.screen_orientation"))
	Tuning.tuning_changed.connect(_on_tuning_changed)
	_pause.set_target_label(DummyDriver.Mode.keys()[_target_driver.mode])


## `EXPLODE BARREL` (T-007c demo): explosion ahead of the player + trauma (real barrels: T-015).
func explode_ahead() -> Explosion:
	var car: ChassisPhysics = _cars[PLAYER_SLOT]
	var ahead: Vector3 = car.global_position - car.global_basis.z * EXPLOSION_AHEAD_M
	var boom: Explosion = (load(Explosion.SCENE) as PackedScene).instantiate()
	add_child(boom)
	boom.global_position = Vector3(ahead.x, 0.0, ahead.z)
	boom.play()
	camera.add_trauma(Tuning.get_float("vfx.explosion_trauma"))
	return boom


func _refill_boost() -> void:
	if Authority.require(&"refill_boost"):
		_meters[PLAYER_SLOT].value = Tuning.get_float("driving.boost_meter_max")


func _cycle_target_mode() -> void:
	var next: int = (_target_driver.mode + 1) % DummyDriver.Mode.size()
	_target_driver.mode = next as DummyDriver.Mode
	set_car_driver(TARGET_SLOT, _target_driver)
	_pause.set_target_label(DummyDriver.Mode.keys()[next])


func _debug_snapshot() -> Dictionary:
	var players: Array = []
	for slot: int in _cars.size():
		var car: ChassisPhysics = _cars[slot]
		var p: Vector3 = car.global_position
		var v: Vector3 = car.linear_velocity
		players.append({"label": LABELS[slot], "veh": VehicleRegistry.ref_id(car.vehicle_id),
			"details": "`pos=(%.1f, %.1f, %.1f)` `vel=(%.1f, %.1f, %.1f)` `speed=%.1f` `boost=%d` `tilt=%.0f°`"
			% [p.x, p.y, p.z, v.x, v.y, v.z, car.forward_speed(), roundi(_meters[slot].value), car.tilt_deg()]})
	return {"screen": "ui:sandbox", "arena": REF_ID, "players": players}


## `HIT TARGET` (T-012): 25 dmg to the target -> smoke, fire, KO Takedown (`Reset cars` undoes).
func _hit_target() -> void:
	if Authority.is_authority: combat.hulls[TARGET_SLOT].apply_damage(25, "debug")
