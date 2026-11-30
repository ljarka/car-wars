## Input controls (T-005, ADR 0011): gesture thresholds, zone ownership with two simultaneous
## touches, safe-area offsets, steer pads, gyro curve x both orientations x both alignment flags
## x invert, orientation lock mapping.
extends TestCase

const G: float = 9.81
var _cfg: TuningConfig


func before_each() -> void:
	_cfg = TuningConfig.from_files("res://config/tuning_schema.json", "res://config/default_tuning.json")


func test_swipes_thresholds_and_windows() -> void:
	var g: GestureRecognizer = GestureRecognizer.new(_cfg, 2.0)  # 2 px per dp
	g.touch_down(0, Vector2(100, 500), 0.0)
	assert_eq(g.touch_move(0, Vector2(100, 420), 50.0), GestureRecognizer.Gesture.NONE, "40 dp < 48 dp")
	assert_eq(g.touch_move(0, Vector2(100, 400), 80.0), GestureRecognizer.Gesture.SWIPE_UP, "50 dp up")
	assert_eq(g.touch_up(0, Vector2(100, 300), 120.0), GestureRecognizer.Gesture.NONE, "one gesture per touch")
	g.touch_down(1, Vector2(100, 300), 1000.0)
	assert_eq(g.touch_up(1, Vector2(100, 420), 1100.0), GestureRecognizer.Gesture.SWIPE_DOWN, "60 dp down")
	g.touch_down(2, Vector2(100, 500), 2000.0)
	assert_eq(g.touch_up(2, Vector2(100, 380), 2350.0), GestureRecognizer.Gesture.NONE, "too slow (> 300 ms)")
	g.touch_down(3, Vector2(100, 500), 3000.0)
	assert_eq(g.touch_up(3, Vector2(180, 400), 3100.0), GestureRecognizer.Gesture.NONE, "too diagonal")


func test_double_swipe_window() -> void:
	var g: GestureRecognizer = GestureRecognizer.new(_cfg, 1.0)
	g.touch_down(0, Vector2(100, 500), 0.0)
	assert_eq(g.touch_up(0, Vector2(100, 400), 100.0), GestureRecognizer.Gesture.SWIPE_UP, "first")
	g.touch_down(0, Vector2(100, 500), 250.0)
	assert_eq(g.touch_up(0, Vector2(100, 400), 440.0), GestureRecognizer.Gesture.DOUBLE_SWIPE_UP,
			"second ends 440 ms after the first started")
	g.touch_down(0, Vector2(100, 500), 1000.0)
	g.touch_up(0, Vector2(100, 400), 1100.0)
	g.touch_down(0, Vector2(100, 500), 1300.0)
	assert_eq(g.touch_up(0, Vector2(100, 400), 1460.0), GestureRecognizer.Gesture.SWIPE_UP,
			"460 ms > 450 ms window -> plain swipe")


func test_zone_ownership_two_touches() -> void:
	var z: TouchZones = TouchZones.new(_cfg)
	z.configure(Rect2(0, 0, 1920, 1080), 2.0, true)
	assert_eq(z.begin(0, Vector2(300, 700)), TouchZones.Zone.LEFT, "left thumb")
	assert_eq(z.begin(1, Vector2(1500, 500)), TouchZones.Zone.RIGHT, "right thumb")
	assert_eq(z.zone_of(0), TouchZones.Zone.LEFT, "slide across the centre keeps the owner")
	assert_eq(z.active_in(TouchZones.Zone.RIGHT), 1, "fire held")
	assert_eq(z.classify(Vector2(1000, 50)), TouchZones.Zone.TOP, "top strip")
	assert_true(z.special_rect.size.x >= 96.0 * 2.0, "special >= 96 dp")
	assert_eq(z.classify(z.special_rect.get_center()), TouchZones.Zone.SPECIAL, "special button")
	assert_eq(z.end(1), TouchZones.Zone.RIGHT, "released")
	assert_eq(z.active_in(TouchZones.Zone.RIGHT), 0, "fire released")


func test_safe_area_offset_and_pads() -> void:
	var z: TouchZones = TouchZones.new(_cfg)
	z.configure(Rect2(100, 0, 1720, 1080), 1.0, false)
	assert_eq(z.classify(Vector2(50, 600)), TouchZones.Zone.NONE, "camera cutout outside the safe area")
	assert_near(z.split_x, 100.0 + 860.0, 1e-3, "split inside the safe area")
	assert_true(z.special_rect.end.x <= 1820.0, "special inside the safe area")
	assert_eq(z.classify(z.pad_left_rect.get_center()), TouchZones.Zone.PAD_LEFT, "pad left (tilt off)")
	assert_eq(z.classify(z.pad_right_rect.get_center()), TouchZones.Zone.PAD_RIGHT, "pad right")
	z.configure(Rect2(100, 0, 1720, 1080), 1.0, true)
	assert_eq(z.classify(z.pad_left_rect.get_center()), TouchZones.Zone.LEFT, "no pads with tilt on")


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


func test_orientation_lock_mapping() -> void:
	assert_eq(OrientationLock.orientation_for_rotation(1), DisplayServer.SCREEN_LANDSCAPE, "ROTATION_90")
	assert_eq(OrientationLock.orientation_for_rotation(3), DisplayServer.SCREEN_REVERSE_LANDSCAPE, "ROTATION_270")
	assert_eq(OrientationLock.orientation_for_rotation(-1), DisplayServer.SCREEN_LANDSCAPE, "desktop")
	assert_eq(OrientationLock.lock_current_landscape(), DisplayServer.SCREEN_LANDSCAPE, "desktop lock")
	OrientationLock.unlock()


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
