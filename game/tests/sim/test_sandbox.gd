## Sandbox (T-007a): loads with both cars, the player car drives 10 s without anomalies (scripted
## steer + boost/denied), the dummy target circles, and driver swaps take effect.
extends TestCase

const SCENE: String = "res://arenas/sandbox/sandbox.tscn"
const TEN_S: int = 600
const THREE_S: int = 180
const MAX_SANE_SPEED: float = 60.0
const ARENA_HALF: float = 41.0
const BOOST_TICK: int = 60


## Player stand-in: DRIVE with a slow weave; two boost presses at `BOOST_TICK` (the second one
## must be denied: start 50 - cost 40 leaves 10).
class ScriptDriver:
	extends RefCounted
	var ticks: int = 0
	var boosts: int = 0

	func next_input(_car: ChassisPhysics, _sim_delta: float) -> PlayerInput:
		ticks += 1
		var input: PlayerInput = PlayerInput.new()
		input.throttle = 1.0
		input.steer = 0.5 * sin(ticks / 90.0)
		if ticks == BOOST_TICK or ticks == BOOST_TICK + 1:
			boosts += 1
		input.boost_counter = boosts
		return input


var _sandbox: Sandbox


func before_each() -> void:
	tick_budget = 1500
	_sandbox = (load(SCENE) as PackedScene).instantiate()
	add_child(_sandbox)
	await await_physics_frames(2)


func after_each() -> void:
	_sandbox.queue_free()
	await await_process_frames(1)


func test_sandbox_loads() -> void:
	assert_eq(_sandbox.spawn_points.size(), 2, "two spawns from layout.json")
	assert_true(_sandbox.get_car(Sandbox.PLAYER_SLOT) is ChassisPhysics, "player car")
	assert_true(_sandbox.get_car(Sandbox.TARGET_SLOT) is ChassisPhysics, "target car")
	assert_true(_sandbox.get_driver(Sandbox.PLAYER_SLOT) is LocalInputDriver, "local input drives P1")
	assert_true(_sandbox.get_driver(Sandbox.TARGET_SLOT) is DummyDriver, "dummy drives P2")
	assert_true(_sandbox.camera.target == _sandbox.get_car(Sandbox.PLAYER_SLOT), "camera follows P1")


func test_reset_cars_centres_the_throttle() -> void:
	_sandbox.controller.slider.value = 0.7
	_sandbox.reset_cars()
	assert_eq(_sandbox.controller.current_input().throttle, 0.0, "reset centres the lever")


func test_pause_screen_button_cycles_the_saved_orientation() -> void:
	var pause: SandboxPause = _sandbox.get_node("Pause")
	var before: int = Tuning.get_int("controls.screen_orientation")
	pause.screen_requested.emit()
	assert_eq(Tuning.get_int("controls.screen_orientation"), (before + 1) % 3, "Auto -> left -> right")
	var label: String = (pause.get_node("Panel/Box/Screen") as Button).text
	assert_true(label.length() > 0, "label updated: %s" % label)
	Tuning.set_value("controls.screen_orientation", before)


func test_pause_controls_submenu_toggles_gyro_steering() -> void:
	var pause: SandboxPause = _sandbox.get_node("Pause")
	var before: bool = Tuning.get_bool("controls.tilt_enabled")
	pause.show_panel(true)
	(pause.get_node("Panel/Box/ControlsBtn") as Button).pressed.emit()
	assert_true((pause.get_node("Panel/ControlsPage") as Control).visible, "controls page opens")
	assert_false((pause.get_node("Panel/Box") as Control).visible, "main page hidden")
	var steer: Button = pause.get_node("Panel/ControlsPage/SteerBtn")
	var recenter: Button = pause.get_node("Panel/ControlsPage/RecenterBtn")
	steer.pressed.emit()
	assert_eq(Tuning.get_bool("controls.tilt_enabled"), not before, "toggles controls.tilt_enabled")
	assert_eq(_sandbox.controller.tilt_active(), not before, "controller reflects toggle")
	assert_eq(recenter.disabled, before, "re-center enabled only while tilt is on")
	steer.pressed.emit()
	assert_eq(recenter.disabled, not before, "re-center follows the toggle back")
	(pause.get_node("Panel/ControlsPage/BackBtn") as Button).pressed.emit()
	assert_true((pause.get_node("Panel/Box") as Control).visible, "back returns to the main page")
	Tuning.set_value("controls.tilt_enabled", before)
	pause.show_panel(false)


func test_player_drives_10s_without_anomaly() -> void:
	var events: Array[StringName] = []
	var on_event: Callable = func(kind: StringName, _d: Dictionary) -> void: events.append(kind)
	Authority.sim_event.connect(on_event)
	var car: ChassisPhysics = _sandbox.get_car(Sandbox.PLAYER_SLOT)
	_sandbox.set_car_driver(Sandbox.PLAYER_SLOT, ScriptDriver.new())
	var max_speed: float = 0.0
	var boosted: bool = false
	var anomaly: String = ""
	for i: int in TEN_S:
		await get_tree().physics_frame
		var p: Vector3 = car.global_position
		max_speed = maxf(max_speed, car.linear_velocity.length())
		boosted = boosted or car.boosting
		if anomaly == "" and (not p.is_finite() or car.linear_velocity.length() > MAX_SANE_SPEED
				or p.y < -1.0 or absf(p.x) > ARENA_HALF or absf(p.z) > ARENA_HALF):
			anomaly = "tick %d pos=%s vel=%s" % [i, str(p), str(car.linear_velocity)]
	Authority.sim_event.disconnect(on_event)
	print("sandbox drive: max speed %.1f m/s, end %s" % [max_speed, str(car.global_position)])
	assert_eq(anomaly, "", "no anomaly")
	assert_true(max_speed > 10.0, "actually drove")
	assert_true(boosted, "boost became active")
	assert_true(events.has(&"boost_activated"), "boost_activated emitted")
	assert_true(events.has(&"boost_denied"), "second press denied (meter below cost)")


func test_dummy_circles() -> void:
	var car: ChassisPhysics = _sandbox.get_car(Sandbox.TARGET_SLOT)
	var start: Vector3 = car.global_position
	var last_yaw: float = car.global_rotation.y
	var turned: float = 0.0
	var max_dist: float = 0.0
	for i: int in TEN_S:
		await get_tree().physics_frame
		var yaw: float = car.global_rotation.y
		turned += absf(wrapf(yaw - last_yaw, -PI, PI))
		last_yaw = yaw
		max_dist = maxf(max_dist, car.global_position.distance_to(start))
	print("dummy: turned %.0f deg, max distance %.1f m" % [rad_to_deg(turned), max_dist])
	assert_true(turned > TAU, "full circle in 10 s")
	assert_true(max_dist < 30.0, "stays on a circle, not a straight line")


func test_driver_swap() -> void:
	var car: ChassisPhysics = _sandbox.get_car(Sandbox.TARGET_SLOT)
	await await_physics_frames(THREE_S)
	assert_true(car.linear_velocity.length() > 3.0, "circling target moves")
	_sandbox.set_car_driver(Sandbox.TARGET_SLOT, DummyDriver.new(DummyDriver.Mode.IDLE))
	await await_physics_frames(THREE_S)
	assert_true(car.linear_velocity.length() < 0.5, "IDLE driver brakes to a stop")
	_sandbox.set_car_driver(Sandbox.TARGET_SLOT, null)
	await await_physics_frames(2)
	_sandbox.set_car_driver(Sandbox.TARGET_SLOT, DummyDriver.new(DummyDriver.Mode.CIRCLE))
	await await_physics_frames(THREE_S)
	assert_true(car.linear_velocity.length() > 3.0, "swapped back to CIRCLE")


func test_auto_neutral_waits_for_a_settled_landscape_grip() -> void:
	var controller: PlayerInputController = _sandbox.controller
	var tuning: Node = get_node("/root/Tuning")
	tuning.call("set_value", "controls.tilt_enabled", true)
	var roll: Dictionary = {"deg": 90.0}  # portrait-like first samples (emulator default)
	controller.gravity_source = func() -> Vector3:
		var r: float = deg_to_rad(roll["deg"])
		return Vector3(9.81 * sin(r), -9.81 * cos(r), 0.0)
	await await_process_frames(10)
	assert_eq(controller.gyro.neutral_deg, 0.0, "portrait-like samples are not the neutral")
	for i: int in 60:  # fused gravity swinging into landscape over 1 s
		roll["deg"] = lerpf(90.0, 10.0, (i + 1) / 60.0)
		await get_tree().process_frame
	assert_eq(controller.gyro.neutral_deg, 0.0, "no neutral while the grip is still moving")
	await await_process_frames(60)  # held still > auto_center_settle_ms
	assert_near(controller.gyro.neutral_deg, 10.0, Tuning.get_float("controls.gyro_deadzone_deg"),
		"neutral captured from the settled landscape grip")
	assert_near(controller.current_input().steer, 0.0, 0.05, "held grip steers straight")
	tuning.call("reset_all")
	tuning.call("save_now")
