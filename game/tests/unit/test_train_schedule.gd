## T-058: the train's timetable is a pure function of time, and the Guest's `WorldClock` follows
## the Host's slowed clock through slow-mo and lost packets.
extends TestCase


func after_each() -> void:
	Tuning.reset_all()


func test_one_pass_per_cycle_in_alternating_directions() -> void:
	var s := TrainSchedule.new()
	var cycle: float = s.cycle_s()
	assert_true(absf(cycle - Tuning.get_float("train.interval_s")) < 0.001, "cycle = interval")
	for pass_i: int in 3:
		var ran: float = 0.0
		var warned: float = 0.0
		var last_x: float = NAN
		for step: int in roundi(cycle * 20.0):
			s.at(float(pass_i) * cycle + float(step) * 0.05)
			assert_eq(s.pass_index, pass_i, "pass index")
			warned += 0.05 if s.warning else 0.0
			if not s.running:
				continue
			ran += 0.05
			if not is_nan(last_x):
				assert_true((s.nose_x - last_x) * s.dir > 0.0, "moves along its direction")
			last_x = s.nose_x
		assert_eq(s.dir, 1.0 if pass_i % 2 == 0 else -1.0, "direction alternates")
		assert_true(absf(ran - (2.0 * TrainSchedule.ENTRY_X + TrainSchedule.LENGTH_M) / s.speed) < 0.15, "pass length")
		assert_true(absf(warned - ran - Tuning.get_float("train.warning_s")) < 0.15, "warned before it comes")


func test_eta_matches_the_position_and_extreme_tuning_keeps_a_whole_pass() -> void:
	Tuning.set_value("train.speed_mps", 12.0)
	Tuning.set_value("train.interval_s", 20.0)
	Tuning.set_value("train.warning_s", 10.0)
	var s := TrainSchedule.new()
	assert_true(s.first_warning_s() >= 0.0, "the warning is never cut")
	for x: float in [-60.0, 0.0, 35.0]:
		for cycle_i: int in 2:
			s.at(float(cycle_i) * s.cycle_s())
			var t: float = float(cycle_i) * s.cycle_s() + s.eta_s(x)
			assert_true(absf(s.at(t).nose_x - x) < 0.01, "nose at %.0f after its ETA" % x)


func test_guest_world_clock_follows_slow_mo_and_lost_packets() -> void:
	for round_running: bool in [false, true]:
		var clock := WorldClock.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = 58
		var host: float = 0.0
		var scale: float = 1.0
		for tick: int in 3600:
			scale = 0.3 if tick % 900 > 600 and tick % 900 < 660 else 1.0
			host += scale
			clock.advance(scale)
			if tick % 2 == 0 and rng.randf() > 0.1:
				var snap := SnapshotState.new()
				snap.sim_tick = tick + 1
				snap.time_scale_percent = roundi(scale * 100.0)
				if round_running:
					snap.match_phase = MatchController.Phase.FIGHTING
					snap.round_time_ms = roundi((120.0 - host / 60.0) * 100.0) * 10
				clock.observe(snap, 0.0)
		assert_true(absf(clock.ticks - host) < 6.0, "off by %.1f ticks" % absf(clock.ticks - host))
