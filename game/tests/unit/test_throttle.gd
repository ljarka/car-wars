## ThrottleSlider, VirtualStick + BoostMeter (specs/game-design.md §2.2), driven by the project defaults.
extends TestCase

var _cfg: TuningConfig


func before_each() -> void:
	_cfg = TuningConfig.from_files("res://config/tuning_schema.json", "res://config/default_tuning.json")


## Track 100 x 400 px at the origin, knob radius 30 -> travel 170 px, centre y 200.
func _slider() -> ThrottleSlider:
	var s: ThrottleSlider = ThrottleSlider.new(_cfg)
	s.configure(Rect2(0, 0, 100, 400), 30.0)
	return s


func _y(value: float) -> float:
	return 200.0 - value * 170.0


func test_slider_grab_drag_and_lever_release() -> void:
	var s: ThrottleSlider = _slider()
	assert_eq(s.grab(0, Vector2(50, 205), 0.0, 0.0), ThrottleSlider.Event.GRAB, "grab knob, no jump")
	assert_eq(s.value, 0.0, "centre = brake & hold")
	assert_eq(s.drag(0, Vector2(50, _y(0.5) + 5.0), 1000.0, 0.0), ThrottleSlider.Event.NONE, "slow move")
	assert_near(s.value, 0.5, 1e-4, "half throttle (grab offset kept)")
	assert_eq(s.drag(1, Vector2(50, 0), 1100.0, 0.0), ThrottleSlider.Event.NONE, "other finger ignored")
	assert_true(s.release(0), "released")
	assert_near(s.value, 0.5, 1e-4, "lever stays where released")
	s.drag(0, Vector2(50, _y(0.04)), 1200.0, 0.0)
	assert_near(s.value, 0.5, 1e-4, "no drag after release")
	s.grab(0, Vector2(50, _y(0.5)), 2000.0, 0.0)
	s.drag(0, Vector2(50, _y(0.04)), 3000.0, 0.0)
	assert_eq(s.value, 0.0, "inside the centre deadzone snaps to 0")
	s.drag(0, Vector2(50, 9999.0), 4000.0, 0.0)
	assert_eq(s.value, -1.0, "clamped at the bottom")
	_cfg.set_value("controls.throttle_spring_return", true)
	s.release(0)
	assert_eq(s.value, 0.0, "spring return option")


func test_slider_track_tap_jumps_and_hard_launch() -> void:
	var s: ThrottleSlider = _slider()
	var events: int = s.grab(0, Vector2(50, 10), 0.0, 0.5)
	assert_eq(s.value, 1.0, "tap on the track jumps the knob to the finger")
	assert_true((events & ThrottleSlider.Event.HARD_LAUNCH) != 0, "flooring it from standstill rumbles")
	s.release(0)
	s.value = 0.0
	events = s.grab(0, Vector2(50, 10), 100.0, 15.0)
	assert_false((events & ThrottleSlider.Event.HARD_LAUNCH) != 0, "no launch rumble when already fast")
	s.release(0)
	s.value = 0.0
	s.grab(0, Vector2(50, 200), 1000.0, 0.0)
	assert_true((s.drag(0, Vector2(50, _y(0.9)), 1050.0, 0.0) & ThrottleSlider.Event.HARD_LAUNCH) != 0, "fast flick up")
	s.release(0)
	s.value = 0.0
	s.grab(0, Vector2(50, 200), 2000.0, 0.0)
	assert_false((s.drag(0, Vector2(50, _y(0.9)), 3000.0, 0.0) & ThrottleSlider.Event.HARD_LAUNCH) != 0, "slow push")


func test_slider_hard_brake_needs_speed_and_flick() -> void:
	var s: ThrottleSlider = _slider()
	s.value = 0.5
	s.grab(0, Vector2(50, _y(0.5)), 0.0, 20.0)
	assert_true((s.drag(0, Vector2(50, _y(-0.9)), 60.0, 20.0) & ThrottleSlider.Event.HARD_BRAKE) != 0, "slam down at speed")
	s.release(0)
	s.value = 0.5
	s.grab(0, Vector2(50, _y(0.5)), 1000.0, 2.0)
	assert_false((s.drag(0, Vector2(50, _y(-0.9)), 1060.0, 2.0) & ThrottleSlider.Event.HARD_BRAKE) != 0, "slow car")


func test_slider_double_tap_at_top_boosts() -> void:
	var s: ThrottleSlider = _slider()
	s.value = 1.0
	assert_eq(s.grab(0, Vector2(50, _y(1.0)), 0.0, 10.0), ThrottleSlider.Event.GRAB, "first tap")
	s.release(0)
	assert_true((s.grab(0, Vector2(50, _y(1.0)), 200.0, 10.0) & ThrottleSlider.Event.BOOST) != 0, "second tap")
	s.release(0)
	assert_false((s.grab(0, Vector2(50, _y(1.0)), 300.0, 10.0) & ThrottleSlider.Event.BOOST) != 0, "third starts over")
	s.release(0)
	assert_false((s.grab(0, Vector2(50, _y(1.0)), 1000.0, 10.0) & ThrottleSlider.Event.BOOST) != 0, "outside window")
	s.release(0)
	s.value = 0.6
	s.grab(0, Vector2(50, _y(0.6)), 1100.0, 10.0)
	s.release(0)
	assert_false((s.grab(0, Vector2(50, _y(0.6)), 1200.0, 10.0) & ThrottleSlider.Event.BOOST) != 0, "not at the top")
	s.nudge(0.5)
	assert_eq(s.value, 1.0, "keyboard step clamps")


func test_virtual_stick_axes_spring_and_double_tap() -> void:
	var st: VirtualStick = VirtualStick.new(_cfg)
	st.configure(Vector2(100, 100), 50.0, 20.0)
	assert_true(st.hit(Vector2(140, 100)) and not st.hit(Vector2(160, 100)), "ring hit test")
	assert_false(st.grab(0, Vector2(150, 100), 0.0), "first grab")
	assert_eq(st.steer(), 1.0, "full right")
	assert_eq(st.throttle(), 0.0, "no throttle")
	st.drag(0, Vector2(100, 0))
	assert_eq(st.throttle(), 1.0, "up = forward (clamped to the ring)")
	st.drag(0, Vector2(103, 130))
	assert_true(st.throttle() < -0.4 and st.steer() == 0.0, "down = brake/reverse, x in deadzone")
	assert_true(st.release(0, 500.0), "released")
	assert_eq(st.throttle(), 0.0, "springs back")
	assert_true(st.grab(0, Vector2(100, 100), 700.0), "grab again within the window = boost")
	st.release(0, 800.0)
	assert_false(st.grab(0, Vector2(100, 100), 2000.0), "late grab")


func test_boost_meter_cost_duration_and_denial() -> void:
	var b: BoostMeter = BoostMeter.new(_cfg)
	assert_eq(b.value, 50.0, "starts at 50")
	assert_true(b.try_activate(), "50 >= 40")
	assert_near(b.value, 10.0, 1e-9, "cost 40")
	assert_true(b.is_active(), "active")
	assert_near(b.speed_multiplier(), 1.55, 1e-9, "+55% top speed")
	assert_false(b.try_activate(), "denied below 40")
	for i: int in 108:  # 1.8 s of simulation time
		b.tick(1.0 / 60.0, false)
	assert_false(b.is_active(), "boost ends after 1.8 s sim time")
	assert_eq(b.speed_multiplier(), 1.0, "back to normal")
	assert_near(b.value, 10.0 + 12.0 * 1.8, 1e-6, "recharged 12/s")


func test_boost_duration_uses_sim_time() -> void:
	var b: BoostMeter = BoostMeter.new(_cfg)
	b.try_activate()
	for i: int in 108:  # 108 ticks at time_scale 0.25 = 0.45 s sim
		b.tick(0.25 / 60.0, false)
	assert_true(b.is_active(), "slow-mo stretches the boost in real time")
	assert_near(b.remaining_s(), 1.8 - 0.45, 1e-6, "remaining sim time")


func test_drift_bonus_pad_and_cap() -> void:
	var b: BoostMeter = BoostMeter.new(_cfg)
	b.tick(1.0, true)
	assert_near(b.value, 50.0 + 12.0 + 18.0, 1e-6, "drift adds 18/s")
	b.add_pad()
	assert_eq(b.value, 100.0, "capped at 100")
	b.reset_round()
	assert_eq(b.value, 50.0, "round reset")
