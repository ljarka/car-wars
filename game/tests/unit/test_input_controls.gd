## Input controls (T-005, ADR 0011): zone ownership with two simultaneous touches, safe-area
## offsets, throttle slider / stick placement, gyro curve x both orientations x both alignment
## flags x invert, orientation lock mapping.
extends TestCase

const G: float = 9.81
var _cfg: TuningConfig


func before_each() -> void:
	_cfg = TuningConfig.from_files("res://config/tuning_schema.json", "res://config/default_tuning.json")


func test_zone_ownership_two_touches() -> void:
	var z: TouchZones = TouchZones.new(_cfg)
	z.configure(Rect2(0, 0, 1920, 1080), 2.0, true)
	assert_eq(z.begin(0, Vector2(1500, 500)), TouchZones.Zone.DRIVE, "right thumb (drive half)")
	assert_eq(z.begin(1, Vector2(300, 500)), TouchZones.Zone.FIRE, "left thumb fires")
	assert_eq(z.zone_of(0), TouchZones.Zone.DRIVE, "slide across the centre keeps the owner")
	assert_eq(z.active_in(TouchZones.Zone.FIRE), 1, "fire held")
	assert_eq(z.classify(Vector2(1000, 50)), TouchZones.Zone.TOP, "top strip")
	assert_true(z.special_rect.size.x >= 96.0 * 2.0, "special >= 96 dp")
	assert_eq(z.classify(z.special_rect.get_center()), TouchZones.Zone.SPECIAL, "special button")
	assert_eq(z.classify(z.boost_rect.get_center()), TouchZones.Zone.BOOST, "boost button above special")
	assert_true(z.boost_rect.end.y <= z.special_rect.position.y, "boost sits above special")
	assert_true(z.special_rect.end.x < z.split_x, "special bottom-left")
	assert_eq(z.end(1), TouchZones.Zone.FIRE, "released")
	assert_eq(z.active_in(TouchZones.Zone.FIRE), 0, "fire released")


func test_safe_area_offset_slider_and_stick() -> void:
	var z: TouchZones = TouchZones.new(_cfg)
	z.configure(Rect2(100, 0, 1720, 1080), 1.0, false)
	assert_eq(z.classify(Vector2(50, 600)), TouchZones.Zone.NONE, "camera cutout outside the safe area")
	assert_near(z.split_x, 100.0 + 860.0, 1e-3, "split inside the safe area")
	assert_true(z.special_rect.position.x >= 100.0, "special inside the safe area")
	assert_eq(z.classify(z.stick_center), TouchZones.Zone.STICK, "stick (tilt off)")
	assert_eq(z.classify(z.slider_rect.get_center()), TouchZones.Zone.STICK, "no slider with tilt off")
	assert_true(z.stick_center.x + z.stick_radius <= 1820.0, "stick inside the safe area (right)")
	z.configure(Rect2(100, 0, 1720, 1080), 1.0, true)
	assert_eq(z.classify(z.slider_rect.get_center()), TouchZones.Zone.SLIDER, "slider (tilt on)")
	assert_eq(z.classify(z.stick_center - Vector2(z.stick_radius * 0.9, 0)), TouchZones.Zone.DRIVE,
			"no stick with tilt on; rest of the right half is inert")
	assert_true(z.slider_rect.end.y <= 1080.0 and z.slider_rect.end.x <= 1820.0, "slider bottom-right")
	z.configure(Rect2(100, 0, 1720, 1080), 1.0, true, false)
	assert_true(z.slider_rect.position.x < 300.0 and z.special_rect.end.x > 1600.0, "camera right: mirrored")
	assert_eq(z.classify(Vector2(1500, 500)), TouchZones.Zone.FIRE, "camera right: right half fires")
	assert_eq(z.classify(z.slider_rect.get_center()), TouchZones.Zone.SLIDER, "slider bottom-left")
	z.configure(Rect2(0, 0, 1920, 300), 4.0, true)
	assert_true(z.slider_rect.position.y >= z.top_y, "short screens shrink the slider below the top strip")


## Screen-space gravity of a landscape phone turned clockwise (steer right) by `deg`.
func _screen_gravity(deg: float) -> Vector3:
	return Vector3(G * sin(deg_to_rad(deg)), -G * cos(deg_to_rad(deg)), 0.0)


## Device-natural vector that GyroProcessor.align(..., rotation) turns into `screen`.
func _natural(screen: Vector3, rotation: int) -> Vector3:
	match rotation:
		1:
			return Vector3(screen.y, -screen.x, screen.z)
		3:
			return Vector3(-screen.y, screen.x, screen.z)
	return screen


func test_gyro_curve_orientations_alignment_invert() -> void:
	var deadzone: float = _cfg.get_float("controls.gyro_deadzone_deg")
	var max_tilt: float = _cfg.get_float("controls.gyro_max_tilt_deg")
	var expected_mid: float = pow((20.0 - deadzone) / (max_tilt - deadzone), _cfg.get_float("controls.gyro_curve_exp"))
	for aligned: bool in [true, false]:
		for rotation: int in [1, 3]:
			var label: String = "aligned=%s rotation=%d" % [str(aligned), rotation]
			var gp: GyroProcessor = GyroProcessor.new(_cfg, aligned)
			var gravity: Vector3 = _screen_gravity(20.0)
			gp.update(gravity if aligned else _natural(gravity, rotation), Vector3.ZERO, 0.016, rotation)
			assert_near(gp.steer, expected_mid, 1e-4, "20° right -> curve value (%s)" % label)
			var left: GyroProcessor = GyroProcessor.new(_cfg, aligned)
			gravity = _screen_gravity(-50.0)
			left.update(gravity if aligned else _natural(gravity, rotation), Vector3.ZERO, 0.016, rotation)
			assert_near(left.steer, -1.0, 1e-6, "50° left -> full lock (%s)" % label)
	var dz: GyroProcessor = GyroProcessor.new(_cfg)
	dz.update(_screen_gravity(3.0), Vector3.ZERO, 0.016, 1)
	assert_eq(dz.steer, 0.0, "inside the deadzone")
	_cfg.set_value("controls.tilt_invert", true)
	var inv: GyroProcessor = GyroProcessor.new(_cfg)
	inv.update(_screen_gravity(20.0), Vector3.ZERO, 0.016, 1)
	assert_near(inv.steer, -expected_mid, 1e-4, "tilt_invert flips the sign")


func test_gyro_calibration_and_smoothing() -> void:
	var gp: GyroProcessor = GyroProcessor.new(_cfg)
	gp.update(_screen_gravity(10.0), Vector3.ZERO, 0.016, 1)
	gp.calibrate()
	assert_near(gp.neutral_deg, 10.0, 1e-3, "neutral captured")
	gp.update(_screen_gravity(10.0), Vector3.ZERO, 0.016, 1)
	assert_eq(gp.steer, 0.0, "held at neutral -> straight")
	gp.update(_screen_gravity(40.0), Vector3.ZERO, 0.016, 1)
	assert_true(gp.filtered_roll_deg > 10.0 and gp.filtered_roll_deg < 40.0, "low-pass lags a step")
	for i: int in 60:
		gp.update(_screen_gravity(40.0), Vector3.ZERO, 0.016, 1)
	assert_near(gp.filtered_roll_deg, 40.0, 0.01, "converges within 1 s")
	gp.update(Vector3.ZERO, Vector3.ZERO, 0.016, 1)
	assert_near(gp.filtered_roll_deg, 40.0, 0.01, "no sensor -> keeps last value")


func test_gyro_compensates_stale_180_rotation_after_reverse_landscape() -> void:
	var gp: GyroProcessor = GyroProcessor.new(_cfg, true)
	var true_g: Vector3 = _screen_gravity(20.0)
	gp.update(true_g, Vector3.ZERO, 0.016, 1)
	var expected_steer: float = gp.steer
	assert_true(expected_steer > 0.2, "normal ROTATION_90 steers right")

	# After a 180 deg flip to ROTATION_270 without Android onConfigurationChanged, Godot returns (-x, -y, z).
	var stale_g: Vector3 = Vector3(-true_g.x, -true_g.y, true_g.z)
	gp.update(stale_g, Vector3.ZERO, 0.016, 3)
	assert_near(gp.filtered_roll_deg, 20.0, 0.01, "stale 180 deg gravity unflipped back to +20 deg")
	assert_near(gp.steer, expected_steer, 1e-4, "steering matches ROTATION_90 after 180 deg flip")

	# Tilting left (-20 deg) under stale 180 deg gravity still steers left cleanly.
	var true_left: Vector3 = _screen_gravity(-20.0)
	var stale_left: Vector3 = Vector3(-true_left.x, -true_left.y, true_left.z)
	for _i: int in 60:
		gp.update(stale_left, Vector3.ZERO, 0.016, 3)
	assert_near(gp.steer, -expected_steer, 0.01, "left tilt steers left under stale 180 deg gravity")


func test_drive_side_opposite_the_camera() -> void:
	var none: Array[Rect2] = []
	assert_true(TouchZones.drive_side_for(none, 2400.0, 1), "ROTATION_90: camera left -> drive right")
	assert_false(TouchZones.drive_side_for(none, 2400.0, 3), "ROTATION_270: camera right -> drive left")
	assert_true(TouchZones.drive_side_for(none, 1920.0, -1), "desktop -> drive right")
	var right_hole: Array[Rect2] = [Rect2(2300, 500, 60, 60)]
	assert_false(TouchZones.drive_side_for(right_hole, 2400.0, 1), "cutout wins over rotation")
	var left_hole: Array[Rect2] = [Rect2(20, 500, 60, 60)]
	assert_true(TouchZones.drive_side_for(left_hole, 2400.0, 3), "cutout on the left -> drive right")


func test_orientation_lock_mapping() -> void:
	assert_eq(OrientationLock.orientation_for_rotation(1), DisplayServer.SCREEN_LANDSCAPE, "ROTATION_90")
	assert_eq(OrientationLock.orientation_for_rotation(3), DisplayServer.SCREEN_REVERSE_LANDSCAPE, "ROTATION_270")
	assert_eq(OrientationLock.orientation_for_rotation(-1), DisplayServer.SCREEN_LANDSCAPE, "desktop")
	assert_eq(OrientationLock.lock_current_landscape(), DisplayServer.SCREEN_LANDSCAPE, "desktop lock")
	OrientationLock.unlock()
	assert_eq(OrientationLock.fixed_orientation(0), -1, "auto")
	assert_eq(OrientationLock.fixed_orientation(1), DisplayServer.SCREEN_LANDSCAPE, "camera left")
	assert_eq(OrientationLock.fixed_orientation(2), DisplayServer.SCREEN_REVERSE_LANDSCAPE, "camera right")
	assert_eq(OrientationLock.fixed_orientation(1, true), DisplayServer.SCREEN_REVERSE_LANDSCAPE, "iPhone camera left")
	assert_eq(OrientationLock.fixed_orientation(2, true), DisplayServer.SCREEN_LANDSCAPE, "iPhone camera right")
	for side: int in [1, 3]:
		var locked: int = OrientationLock.auto_lock_orientation(side, true)
		assert_eq(IosRotation.resolve(Vector3.ZERO, locked, 0), side, "iPhone auto lock keeps the held side")


func test_switching_tilt_on_centres_the_current_grip() -> void:
	Tuning.set_value("controls.tilt_enabled", false)
	var pic: PlayerInputController = PlayerInputController.new()
	var grip: Vector3 = Vector3(sin(deg_to_rad(25.0)), -cos(deg_to_rad(25.0)), 0.0) * 9.81
	pic.gravity_source = func() -> Vector3: return grip
	pic.gyro_source = func() -> Vector3: return Vector3.ZERO
	add_child(pic)
	Tuning.set_value("controls.auto_center_settle_ms", 0.0)
	Tuning.set_value("controls.tilt_enabled", true)
	await await_process_frames(3)
	assert_near(pic.gyro.neutral_deg, 25.0, 0.1, "the held angle is the centre")
	assert_near(pic.current_input().steer, 0.0, 0.01, "no steering until the phone turns")
	pic.queue_free()
	Tuning.reset_all()


## Device-frame gravity as logged on the owner's iPhone (camera left, phone leaning back).
func test_iphone_portrait_frame_tilt() -> void:
	var free: int = DisplayServer.SCREEN_SENSOR_LANDSCAPE
	assert_eq(IosRotation.resolve(Vector3(-6.72, -0.75, -7.1), free, 3), 1, "camera left")
	assert_eq(IosRotation.resolve(Vector3(6.72, 0.75, -7.1), free, 1), 3, "camera right")
	assert_eq(IosRotation.resolve(Vector3(1.0, 0.0, -9.7), free, 3), 3, "near flat keeps the side")
	for side: int in [1, 3]:
		var gp: GyroProcessor = GyroProcessor.new(Tuning.config, false)
		for deg: float in [0.0, 20.0, -20.0]:
			# Screen-space gravity for a clockwise (right) turn, rotated back into the device frame.
			var g: Vector3 = Vector3(sin(deg_to_rad(deg)), -cos(deg_to_rad(deg)), 0.0) * 9.81
			var device: Vector3 = GyroProcessor.align(g, 4 - side)
			assert_eq(IosRotation.resolve(device, free, side), side, "side stable while steering")
			gp.reset()
			gp.update(device, Vector3.ZERO, 0.016, side)
			assert_near(gp.raw_roll_deg, deg, 0.1, "roll on side %d" % side)


func test_player_input_one_shot_counters_wrap_in_u8_space() -> void:
	var before: PlayerInput = PlayerInput.new()
	before.boost_counter = 255
	before.special_counter = 254
	var after: PlayerInput = PlayerInput.new()
	after.boost_counter = 1
	after.special_counter = 1
	assert_eq(after.boost_presses_since(before), 2, "255 -> 1 wrap yields two boost presses")
	assert_eq(after.special_presses_since(before), 3, "254 -> 1 wrap yields three special presses")
	var invalid_jump: PlayerInput = PlayerInput.new()
	invalid_jump.boost_counter = 200
	assert_eq(invalid_jump.boost_presses_since(before), 0, "implausible backward jump rejected")


## STATUS follow-up from T-007b: a touch the GUI takes (a visible Button) must not fire, while the
## same zone outside the button still fires. Goes through the real viewport (`push_input`).
func test_touch_on_ui_button_does_not_fire() -> void:
	var pic: PlayerInputController = PlayerInputController.new()
	add_child(pic)
	var vis: Rect2 = get_viewport().get_visible_rect()
	pic.configure_zones(vis, 1.0, true)  # drive right -> left half fires
	var layer: CanvasLayer = CanvasLayer.new()
	add_child(layer)
	var button: Button = Button.new()
	button.position = Vector2(vis.size.x * 0.1, vis.size.y * 0.45)
	button.size = Vector2(160.0, 80.0)
	layer.add_child(button)
	await await_process_frames(1)
	var on_button: Vector2 = button.get_global_rect().get_center()
	assert_eq(pic.zones.classify(on_button), TouchZones.Zone.FIRE, "button sits in the fire zone")
	_touch(0, on_button, true)
	assert_false(pic.current_input().fire_held, "touch on a Button does not fire")
	_touch(0, on_button, false)
	var beside: Vector2 = on_button + Vector2(0.0, 200.0)
	assert_eq(pic.zones.classify(beside), TouchZones.Zone.FIRE, "free spot in the fire zone")
	_touch(1, beside, true)
	assert_true(pic.current_input().fire_held, "touch beside the button fires")
	_touch(1, beside, false)
	assert_false(pic.current_input().fire_held, "release stops firing")
	button.hide()
	_touch(2, on_button, true)
	assert_true(pic.current_input().fire_held, "hidden button no longer blocks")
	_touch(2, on_button, false)
	layer.queue_free()
	pic.queue_free()


## iOS repeats `pressed` with `long_press` after 0.5 s; by then the thumb can be outside the ring or
## over a button. The touch must stay with the stick, and a lost release must not jam it.
func test_ios_long_press_repeat_keeps_the_stick_touch() -> void:
	Tuning.set_value("controls.tilt_enabled", false)
	var pic: PlayerInputController = PlayerInputController.new()
	add_child(pic)
	var vis: Rect2 = get_viewport().get_visible_rect()
	pic.configure_zones(vis, 1.0, true)
	var outside: Vector2 = pic.stick.center - Vector2(pic.stick.radius * 1.3, 0.0)
	var layer: CanvasLayer = CanvasLayer.new()
	add_child(layer)
	var button: Button = Button.new()
	button.position = outside - Vector2(10, 10)
	button.size = Vector2(20, 20)
	button.hide()
	layer.add_child(button)
	for over_button: bool in [false, true]:
		_touch(0, pic.stick.center, true)
		_drag(0, outside)
		button.visible = over_button
		_touch(0, outside, true, true)
		button.hide()
		assert_near(pic.stick.steer(), -1.0, 0.01, "still full left after the repeat")
		_drag(0, pic.stick.center)
		assert_near(pic.stick.steer(), 0.0, 0.01, "still follows the thumb")
		_drag(0, outside)
		_touch(0, outside, false)
		assert_false(pic.stick.grabbed, "released (button %s)" % over_button)
		assert_near(pic.stick.steer(), 0.0, 0.01, "springs back")
	var boosts: int = pic.current_input().boost_counter
	_touch(1, pic.zones.boost_rect.get_center(), true)
	_touch(1, pic.zones.boost_rect.get_center(), true, true)
	_touch(1, pic.zones.boost_rect.get_center(), false)
	assert_eq(pic.current_input().boost_counter, boosts + 1, "holding BOOST counts once")
	_touch(0, pic.stick.center, true)
	_drag(0, outside)
	pic.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_false(pic.stick.grabbed, "leaving the app releases the stick")
	layer.queue_free()
	pic.queue_free()
	Tuning.reset_all()


func _drag(index: int, pos: Vector2) -> void:
	var ev: InputEventScreenDrag = InputEventScreenDrag.new()
	ev.index = index
	ev.position = pos
	get_viewport().push_input(ev, true)


func _touch(index: int, pos: Vector2, pressed: bool, long_press: bool = false) -> void:
	var ev: InputEventScreenTouch = InputEventScreenTouch.new()
	ev.index = index
	ev.position = pos
	ev.pressed = pressed
	ev.long_press = long_press
	get_viewport().push_input(ev, true)  # viewport coords (headless window stretch differs)
