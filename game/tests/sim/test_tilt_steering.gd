## Tilt steering end to end (T-005): fake gravity -> PlayerInputController -> car turns; a live
## change of `controls.gyro_max_tilt_deg` immediately changes the steering; keyboard path; touch
## slider and stick through `handle_event`.
extends TestCase

var _world: Node3D
var _tilt_deg: float = 0.0


func before_each() -> void:
	tick_budget = 900
	_world = Node3D.new()
	add_child(_world)
	ChassisFixture.build_ground(_world)


func after_each() -> void:
	var tuning: Node = get_node("/root/Tuning")
	tuning.call("reset_all")
	tuning.call("save_now")
	_world.queue_free()


func _gravity() -> Vector3:
	return Vector3(9.81 * sin(deg_to_rad(_tilt_deg)), -9.81 * cos(deg_to_rad(_tilt_deg)), 0.0)


func test_tilt_turns_car_and_tuning_applies_live() -> void:
	get_node("/root/Tuning").call("set_value", "controls.tilt_enabled", true)
	var controller: PlayerInputController = PlayerInputController.new()
	controller.gravity_source = _gravity
	controller.gyro_source = func() -> Vector3: return Vector3.ZERO
	controller.rotation_source = func() -> int: return 1
	_world.add_child(controller)
	controller.calibrate()  # neutral = level; no auto-centre on the constant tilt below
	var car: ChassisPhysics = ChassisFixture.spawn_car(_world, Vector3(0, 1.2, 0))
	controller.handle_event(_key(&"throttle_up"))
	assert_eq(controller.current_input().throttle, 1.0, "holding W -> full throttle")
	_tilt_deg = 15.0
	var steer_before: float = 0.0
	for i: int in 90:
		await get_tree().physics_frame
		controller.forward_speed = car.forward_speed()
		car.set_input(controller.current_input())
		steer_before = controller.current_input().steer
	var tuning: Node = get_node("/root/Tuning")
	tuning.call("set_value", "controls.gyro_max_tilt_deg", 15.0)
	await await_process_frames(2)  # process_frame fires before the nodes' _process of that frame
	var steer_after: float = controller.current_input().steer
	for i: int in 30:
		await get_tree().physics_frame
		car.set_input(controller.current_input())
	var heading: Vector3 = -car.global_transform.basis.z
	print("tilt 15°: steer %.3f -> %.3f after max_tilt 35->15, heading %s" % [steer_before, steer_after, str(heading)])
	assert_true(steer_before > 0.2 and steer_before < 0.5, "15° of 35° -> partial right")
	assert_near(steer_after, 1.0, 1e-3, "live change: 15° is now full lock")
	assert_true(heading.x > 0.2, "car turned right")


func test_keyboard_boost_and_special_counters() -> void:
	var controller: PlayerInputController = PlayerInputController.new()
	controller.gravity_source = func() -> Vector3: return Vector3.ZERO
	_world.add_child(controller)
	var before: PlayerInput = controller.current_input()
	controller.handle_event(_key(&"boost"))
	controller.handle_event(_key(&"special"))
	var after: PlayerInput = controller.current_input()
	assert_eq(after.boost_presses_since(before), 1, "boost counter")
	assert_eq(after.special_presses_since(before), 1, "special counter")
	controller.handle_event(_key(&"throttle_up", true))
	assert_eq(controller.current_input().throttle, 1.0, "W held = full throttle")
	controller.handle_event(_key(&"throttle_up", false))
	assert_eq(controller.current_input().throttle, 0.0, "W released = coast")
	controller.handle_event(_key(&"throttle_down", true))
	assert_eq(controller.current_input().throttle, -1.0, "S held = brake / reverse")
	controller.handle_event(_key(&"throttle_down", false))
	assert_eq(controller.current_input().throttle, 0.0, "S released = coast")


func test_touch_slider_and_stick_drive_the_input() -> void:
	get_node("/root/Tuning").call("set_value", "controls.tilt_enabled", true)
	var controller: PlayerInputController = PlayerInputController.new()
	controller.gravity_source = func() -> Vector3: return Vector3.ZERO
	_world.add_child(controller)
	controller.configure_zones(Rect2(0, 0, 1920, 1080), 2.0)
	var slider: ThrottleSlider = controller.slider
	var knob: Vector2 = slider.knob_center()
	controller.handle_event(_touch(3, knob, true))
	assert_true(slider.grabbed, "knob grabbed")
	controller.handle_event(_drag(3, knob - Vector2(0, slider.travel() * 0.5)))
	assert_near(controller.current_input().throttle, 0.5, 0.01, "slider half up")
	controller.handle_event(_touch(4, Vector2(400, 500), true))
	assert_true(controller.current_input().fire_held, "left thumb fires meanwhile")
	controller.handle_event(_touch(3, knob, false))
	assert_near(controller.current_input().throttle, 0.5, 0.01, "lever stays after release")
	get_node("/root/Tuning").call("set_value", "controls.tilt_enabled", false)
	assert_eq(controller.current_input().throttle, 0.0, "tilt off resets the hidden slider")
	var stick: VirtualStick = controller.stick
	controller.handle_event(_touch(5, stick.center, true))
	controller.handle_event(_drag(5, stick.center + Vector2(stick.radius, -stick.radius) * 0.7))
	await await_process_frames(1)
	var input: PlayerInput = controller.current_input()
	assert_true(input.steer > 0.5 and input.throttle > 0.5, "stick: right + forward")
	controller.handle_event(_touch(5, stick.center, false))
	await await_process_frames(1)
	assert_eq(controller.current_input().throttle, 0.0, "stick springs back")


func _touch(index: int, pos: Vector2, pressed: bool) -> InputEventScreenTouch:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = index
	event.position = pos
	event.pressed = pressed
	return event


func _drag(index: int, pos: Vector2) -> InputEventScreenDrag:
	var event: InputEventScreenDrag = InputEventScreenDrag.new()
	event.index = index
	event.position = pos
	return event


func _key(action: StringName, pressed: bool = true) -> InputEventAction:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = pressed
	return event
