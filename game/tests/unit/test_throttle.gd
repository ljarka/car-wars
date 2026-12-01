## ThrottleSlider, VirtualStick, AccelFeel + BoostMeter (specs/game-design.md §2.2), driven by the project defaults.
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
	assert_eq(s.grab(0, Vector2(50, 205), 0.0), ThrottleSlider.Event.GRAB, "grab knob, no jump")
	assert_eq(s.value, 0.0, "centre = brake & hold")
	assert_eq(s.drag(0, Vector2(50, _y(0.5) + 5.0)), ThrottleSlider.Event.NONE, "move")
	assert_near(s.value, 0.5, 1e-4, "half throttle (grab offset kept)")
	assert_eq(s.drag(1, Vector2(50, 0)), ThrottleSlider.Event.NONE, "other finger ignored")
	assert_true(s.release(0), "released")
	assert_near(s.value, 0.5, 1e-4, "lever stays where released")
	s.drag(0, Vector2(50, _y(0.04)))
	assert_near(s.value, 0.5, 1e-4, "no drag after release")
	s.grab(0, Vector2(50, _y(0.5)), 2000.0)
	s.drag(0, Vector2(50, _y(0.04)))
	assert_eq(s.value, 0.0, "inside the centre deadzone snaps to 0")
	s.drag(0, Vector2(50, 9999.0))
	assert_eq(s.value, -1.0, "clamped at the bottom")
	_cfg.set_value("controls.throttle_spring_return", true)
	s.release(0)
	assert_eq(s.value, 0.0, "spring return option")


func test_slider_track_tap_jumps_and_detents() -> void:
	var s: ThrottleSlider = _slider()
	var events: int = s.grab(0, Vector2(50, 10), 0.0)
	assert_eq(s.value, 1.0, "tap on the track jumps the knob to the finger")
	assert_eq(events, ThrottleSlider.Event.GRAB | ThrottleSlider.Event.DETENT, "top notch")
	assert_eq(s.drag(0, Vector2(50, 0)), ThrottleSlider.Event.NONE, "stays at the top: one notch")
	assert_eq(s.drag(0, Vector2(50, _y(0.5))), ThrottleSlider.Event.NONE, "no notch mid-way")
	assert_eq(s.drag(0, Vector2(50, _y(0.03))), ThrottleSlider.Event.DETENT, "centre notch")
	assert_eq(s.drag(0, Vector2(50, _y(-0.5))), ThrottleSlider.Event.NONE, "leaving the centre")
	assert_eq(s.drag(0, Vector2(50, _y(-1.2))), ThrottleSlider.Event.DETENT, "bottom notch")
	s.drag(0, Vector2(50, _y(0.6)))
	assert_eq(s.drag(0, Vector2(50, _y(-0.6))), ThrottleSlider.Event.DETENT, "crossing the centre in one move")


func test_accel_feel_uses_real_acceleration() -> void:
	var f: AccelFeel = AccelFeel.new(_cfg)
	var dt: float = 1.0 / 60.0
	var speed: float = 0.0
	var launches: int = 0
	f.update(speed, 1.0, dt)
	for i: int in 60:  # 7.5 m/s² engine pull
		speed += 7.5 * dt
		launches += int(f.update(speed, 1.0, dt) == AccelFeel.Kind.HARD_LAUNCH)
	assert_eq(launches, 1, "one hard launch while pulling 7.5 m/s²")
	f.reset()
	f.update(speed, 1.0, dt)
	var gentle: int = 0
	for i: int in 60:  # 3 m/s²
		speed += 3.0 * dt
		gentle += int(f.update(speed, 1.0, dt) != AccelFeel.Kind.NONE)
	assert_eq(gentle, 0, "gentle acceleration is quiet")
	var brakes: int = 0
	for i: int in 60:  # 10 m/s² braking with the lever down
		speed = maxf(speed - 10.0 * dt, 0.0)
		brakes += int(f.update(speed, -1.0, dt) == AccelFeel.Kind.HARD_BRAKE)
	assert_eq(brakes, 1, "one hard brake")
	f.reset()
	speed = 20.0
	f.update(speed, 1.0, dt)
	var crash: int = 0
	for i: int in 20:  # wall hit with the lever forward
		speed = maxf(speed - 40.0 * dt, 0.0)
		crash += int(f.update(speed, 1.0, dt) != AccelFeel.Kind.NONE)
	assert_eq(crash, 0, "crash deceleration with the lever forward is not a brake")


func test_slider_double_tap_at_top_boosts() -> void:
	var s: ThrottleSlider = _slider()
	s.value = 1.0
	assert_eq(s.grab(0, Vector2(50, _y(1.0)), 0.0), ThrottleSlider.Event.GRAB, "first tap")
	s.release(0)
	assert_true((s.grab(0, Vector2(50, _y(1.0)), 200.0) & ThrottleSlider.Event.BOOST) != 0, "second tap")
	s.release(0)
	assert_false((s.grab(0, Vector2(50, _y(1.0)), 300.0) & ThrottleSlider.Event.BOOST) != 0, "third starts over")
	s.release(0)
	assert_false((s.grab(0, Vector2(50, _y(1.0)), 1000.0) & ThrottleSlider.Event.BOOST) != 0, "outside window")
	s.release(0)
	s.value = 0.6
	s.grab(0, Vector2(50, _y(0.6)), 1100.0)
	s.release(0)
	assert_false((s.grab(0, Vector2(50, _y(0.6)), 1200.0) & ThrottleSlider.Event.BOOST) != 0, "not at the top")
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
	assert_eq(b.value, 40.0, "starts full (one boost)")
	assert_true(b.try_activate(), "40 >= 40")
	assert_near(b.value, 0.0, 1e-9, "one boost empties the knob")
	assert_true(b.is_active(), "active")
	assert_near(b.speed_multiplier(), 1.55, 1e-9, "+55% top speed")
	assert_false(b.try_activate(), "denied while empty")
	for i: int in 108:  # 1.8 s of simulation time
		b.tick(1.0 / 60.0, false)
	assert_false(b.is_active(), "boost ends after 1.8 s sim time")
	assert_eq(b.speed_multiplier(), 1.0, "back to normal")
	assert_near(b.value, 12.0 * 1.8, 1e-6, "recharged 12/s")


func test_boost_duration_uses_sim_time() -> void:
	var b: BoostMeter = BoostMeter.new(_cfg)
	b.try_activate()
	for i: int in 108:  # 108 ticks at time_scale 0.25 = 0.45 s sim
		b.tick(0.25 / 60.0, false)
	assert_true(b.is_active(), "slow-mo stretches the boost in real time")
	assert_near(b.remaining_s(), 1.8 - 0.45, 1e-6, "remaining sim time")


func test_drift_bonus_pad_and_cap() -> void:
	var b: BoostMeter = BoostMeter.new(_cfg)
	b.try_activate()
	b.tick(1.0, true)
	assert_near(b.value, 12.0 + 18.0, 1e-6, "drift adds 18/s")
	b.add_pad()
	assert_eq(b.value, 40.0, "capped at one boost")
	b.try_activate()
	b.reset_round()
	assert_eq(b.value, 40.0, "round reset")


func test_boost_button_pulses_when_ready_and_triggers_boost() -> void:
	var ctrl := PlayerInputController.new()
	var hud := DriveControls.new()
	var meter := BoostMeter.new(Tuning.config)
	add_child(ctrl)
	add_child(hud)
	await get_tree().process_frame
	ctrl.configure_zones(Rect2(0, 0, 1920, 1080), 1.0, true)
	hud.bind(ctrl, func() -> BoostMeter: return meter)
	assert_true(hud.is_boost_pulsing(), "boost button pulses when meter is full")
	var tap := InputEventScreenTouch.new()
	tap.index = 0
	tap.pressed = true
	tap.position = ctrl.zones.boost_rect.get_center()
	ctrl.handle_event(tap)
	assert_eq(ctrl.current_input().boost_counter, 1, "tapping boost button requests boost")
	meter.try_activate()
	assert_false(hud.is_boost_pulsing(), "boost button stops pulsing once spent")
	hud.queue_free()
	ctrl.queue_free()
	await get_tree().process_frame
