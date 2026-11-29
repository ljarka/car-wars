## ThrottleStateMachine + BoostMeter (specs/game-design.md §2.2), driven by the project defaults.
extends TestCase

var _cfg: TuningConfig


func before_each() -> void:
	_cfg = TuningConfig.from_files("res://config/tuning_schema.json", "res://config/default_tuning.json")


func test_swipe_up_steps_toward_drive() -> void:
	var t: ThrottleStateMachine = ThrottleStateMachine.new(_cfg, ThrottleStateMachine.State.REVERSE)
	assert_true(t.swipe_up(), "REVERSE -> STOP")
	assert_eq(t.state, ThrottleStateMachine.State.STOP, "stop")
	assert_true(t.swipe_up(), "STOP -> DRIVE")
	assert_false(t.swipe_up(), "DRIVE stays")
	assert_eq(t.throttle_axis(), 1.0, "auto-throttle")


func test_swipe_down_brakes_or_reverses_by_speed() -> void:
	var t: ThrottleStateMachine = ThrottleStateMachine.new(_cfg, ThrottleStateMachine.State.DRIVE)
	assert_true(t.swipe_down(2.1), "fast -> brake")
	assert_eq(t.state, ThrottleStateMachine.State.STOP, "braking")
	assert_true(t.is_braking(), "STOP brakes")
	assert_true(t.swipe_down(2.0), "<= 2.0 m/s -> reverse")
	assert_eq(t.state, ThrottleStateMachine.State.REVERSE, "reverse")
	assert_eq(t.throttle_axis(), -1.0, "reverse axis")
	assert_false(t.swipe_down(-3.0), "reverse stays reverse")
	_cfg.set_value("driving.brake_to_reverse_speed_mps", 5.0)
	t.reset(ThrottleStateMachine.State.DRIVE)
	t.swipe_down(4.0)
	assert_eq(t.state, ThrottleStateMachine.State.REVERSE, "threshold read live from tuning")


func test_double_swipe_always_ends_in_drive() -> void:
	for start: ThrottleStateMachine.State in [ThrottleStateMachine.State.REVERSE,
			ThrottleStateMachine.State.STOP, ThrottleStateMachine.State.DRIVE]:
		var t: ThrottleStateMachine = ThrottleStateMachine.new(_cfg, start)
		t.double_swipe_up()
		assert_eq(t.state, ThrottleStateMachine.State.DRIVE, "from %d" % start)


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
