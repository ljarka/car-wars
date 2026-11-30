## Loopback 2P driving & reconciliation sim tests (T-008b, ADR 0012):
## 80 ms RTT (40 ms each way), 20 ms jitter (10 ms each way), 5% fast-path drop, 60 & 30 Hz send.
## Covers 10 s scripted driving, boost counters, 12 m/s knockback + launch, head-on & side rams,
## 0.35x slow-mo window, event timing, and PositionHistory rewind.
extends TestCase

var _harness: LoopbackHarness = null


func before_each() -> void:
	tick_budget = 1800


func after_each() -> void:
	Engine.time_scale = 1.0
	Tuning.set_value("net.input_send_hz", 60)
	if _harness != null:
		_harness.teardown()
		_harness.queue_free()
		_harness = null


func _make_harness(h_pos: Vector3 = Vector3(-16.0, 1.0, 0.0), h_yaw: float = 0.0,
		g_pos: Vector3 = Vector3(16.0, 1.0, 0.0), g_yaw: float = 0.0,
		rng_seed: int = 17) -> LoopbackHarness:
	_harness = LoopbackHarness.new()
	add_child(_harness)
	_harness.setup(h_pos, h_yaw, g_pos, g_yaw, 40, 10, 0.05, rng_seed)
	return _harness


func test_10s_driving_60hz_and_30hz() -> void:
	for hz: int in [60, 30]:
		Tuning.set_value("net.input_send_hz", hz)
		var h: LoopbackHarness = _make_harness(Vector3(-18.0, 1.0, 0.0), 0.0,
			Vector3(18.0, 1.0, 0.0), 0.0, 100 + hz)
		# Settle cars on ground for 30 ticks (0.5 s).
		await await_physics_frames(30)
		var boost_c: int = 0
		var err_sum: float = 0.0
		var err_max: float = 0.0
		var samples: int = 0
		var neutral_fallbacks: int = 0
		# 600 ticks = 10 s of scripted driving with turns and 2 boost activations.
		for tick: int in 600:
			var steer: float = 0.0
			if tick >= 120 and tick < 240:
				steer = 0.45
			elif tick >= 300 and tick < 420:
				steer = -0.45
			if tick == 90 or tick == 390:
				boost_c += 1
			h.set_guest_input(1, steer, boost_c)
			h.set_host_input(1, 0.15)
			await await_physics_frames(1)
			if tick >= 60:
				var e: float = h.guest_session.prediction.last_pos_error
				err_sum += e
				err_max = maxf(err_max, e)
				samples += 1
				if h.host_session.input_queue.starved_ticks >= 12:
					neutral_fallbacks += 1
		var avg_err: float = err_sum / float(maxi(1, samples))
		print("[T-008b] 10s driving @%dHz: avg_pred_err=%.3fm max_pred_err=%.3fm wall_lead=%.2fm rtt=%.1fms boosts=%d" % [
			hz, avg_err, err_max, h.guest_error_m(), h.guest_session.rtt_ms, h.host_session.guest_boosts_applied])
		assert_true(avg_err < 1.5, "%d Hz: avg Guest prediction error < 1.5 m (got %.3f)" % [hz, avg_err])
		assert_eq(neutral_fallbacks, 0, "%d Hz: no neutral starvation gaps after warm-up" % hz)
		assert_eq(h.host_session.guest_boosts_applied, 2, "%d Hz: both boosts applied once" % hz)
		assert_true(h.guest_session.rtt_ms > 20.0, "%d Hz: RTT measured from input echo" % hz)
		assert_true((h.guest_session.get("_seq_sent_ms") as Dictionary).size() <= 160,
			"%d Hz: sent-seq map bounded" % hz)
		assert_true((h.guest_session.get("_sent_seq_order") as Array).size() <= 160,
			"%d Hz: sent-seq order bounded" % hz)
		after_each()


func test_knockback_and_launch_converge_within_300ms() -> void:
	var h: LoopbackHarness = _make_harness(Vector3(-20.0, 1.0, 0.0), 0.0,
		Vector3(0.0, 1.0, 0.0), 0.0, 201)
	h.set_guest_input(1, 0.0)
	await await_physics_frames(90)

	# Host applies 12 m/s horizontal knockback + 6 m/s launch (impulse = mass * dv).
	var mass: float = h.guest_car_h.mass
	h.host_session.apply_external_impulse(1, Vector3(12.0, 6.0, 0.0) * mass)
	# Wait 300 ms = 18 physics frames (80 ms RTT + authority-follow convergence).
	await await_physics_frames(18)
	var err_300: float = h.guest_error_m()
	print("[T-008b] knockback+launch @300ms: err=%.3fm auth_follows=%d" % [
		err_300, h.guest_session.prediction.authority_follows])
	assert_true(err_300 < 0.5, "knockback+launch converged < 0.5 m within 300 ms (got %.3f)" % err_300)
	assert_true(h.guest_session.prediction.authority_follows + h.guest_session.prediction.hard_snaps > 0,
		"authority-follow triggered")


func test_head_on_and_side_ram_converge() -> void:
	# Head-on ram: cars face each other along Z and drive into each other.
	var h: LoopbackHarness = _make_harness(Vector3(0.0, 1.0, -10.0), 180.0,
		Vector3(0.0, 1.0, 10.0), 0.0, 301)
	await await_physics_frames(20)
	h.set_host_input(1, 0.0)
	h.set_guest_input(1, 0.0)
	var hit_tick: int = -1
	for tick: int in 140:
		await await_physics_frames(1)
		if hit_tick < 0 and h.host_car_h.global_position.distance_to(h.guest_car_h.global_position) < 3.4:
			hit_tick = tick
		if hit_tick >= 0 and tick == hit_tick + 18:
			break
	assert_true(hit_tick > 0, "head-on ram occurred")
	var head_err: float = h.guest_error_m()
	print("[T-008b] head-on ram @+300ms: err=%.3fm" % head_err)
	assert_true(head_err < 0.5, "head-on ram converged < 0.5 m within 300 ms (got %.3f)" % head_err)
	after_each()

	# Side ram: Host T-bones Guest's side.
	h = _make_harness(Vector3(-12.0, 1.0, 0.0), -90.0, Vector3(0.0, 1.0, 0.0), 0.0, 302)
	await await_physics_frames(20)
	h.set_host_input(1, 0.0)
	h.set_guest_input(0, 0.0)
	hit_tick = -1
	for tick: int in 140:
		await await_physics_frames(1)
		if hit_tick < 0 and h.host_car_h.global_position.distance_to(h.guest_car_h.global_position) < 3.0:
			hit_tick = tick
		if hit_tick >= 0 and tick == hit_tick + 18:
			break
	assert_true(hit_tick > 0, "side ram occurred")
	var side_err: float = h.guest_error_m()
	print("[T-008b] side ram @+300ms: err=%.3fm" % side_err)
	assert_true(side_err < 0.5, "side ram converged < 0.5 m within 300 ms (got %.3f)" % side_err)


func test_slowmo_window_stays_bounded_and_recovers() -> void:
	var h: LoopbackHarness = _make_harness(Vector3(-20.0, 1.0, 0.0), 0.0,
		Vector3(0.0, 1.0, 0.0), 0.0, 401)
	h.set_guest_input(1, 0.25)
	await await_physics_frames(60)

	Engine.time_scale = 0.35
	var max_err: float = 0.0
	for _i: int in 45:
		await await_physics_frames(1)
		max_err = maxf(max_err, h.guest_session.prediction.last_pos_error)
	assert_near(h.guest_session.synced_time_scale, 0.35, 0.02, "Guest received 0.35x time_scale")

	Engine.time_scale = 1.0
	for _i: int in 45:
		await await_physics_frames(1)
		max_err = maxf(max_err, h.guest_session.prediction.last_pos_error)
	var final_err: float = h.guest_session.prediction.last_pos_error
	print("[T-008b] slow-mo 0.35x: max_pred_err=%.3fm final_pred_err=%.3fm" % [max_err, final_err])
	assert_true(max_err < 2.0, "slow-mo max error < 2.0 m (got %.3f)" % max_err)
	assert_true(final_err < 0.5, "slow-mo final error < 0.5 m (got %.3f)" % final_err)


func test_events_and_position_history_rewind() -> void:
	var h: LoopbackHarness = _make_harness(Vector3(-15.0, 1.0, 0.0), 0.0,
		Vector3(15.0, 1.0, 0.0), 0.0, 501)
	var received: Array[StringName] = []
	h.guest_authority.connect("sim_event", func(kind: StringName, _d: Dictionary) -> void:
		received.append(kind))
	h.set_guest_input(1, 0.0)
	await await_physics_frames(40)

	var pos_now: Vector3 = h.guest_car_h.global_position
	var pos_past: Vector3 = h.host_authority.call("rewound_position", 1, 150.0)
	assert_true(pos_now.distance_to(pos_past) > 0.5, "PositionHistory rewinds moving car")

	h.host_authority.call("emit", &"boost_denied", {"player_slot": 1})
	h.host_authority.call("emit", &"round_start", {"round_index": 0, "spawn_slots": 0})
	await await_physics_frames(20)
	assert_true(received.has(&"boost_denied"), "own-car event delivered to Guest")
	assert_true(received.has(&"round_start"), "world event delivered at interpolation playhead")


func test_host_session_reconnect_keeps_single_ram_hook_per_car() -> void:
	var h: LoopbackHarness = _make_harness(Vector3(-12.0, 1.0, 0.0), 0.0,
		Vector3(12.0, 1.0, 0.0), 0.0, 601)
	await await_physics_frames(1)
	assert_eq(h.host_car_h.ram_detected.get_connections().size(), 1, "host car has one ram listener")
	assert_eq(h.guest_car_h.ram_detected.get_connections().size(), 1, "guest car has one ram listener")
	h.host_session.teardown()
	assert_eq(h.host_car_h.ram_detected.get_connections().size(), 0, "host listener removed")
	assert_eq(h.guest_car_h.ram_detected.get_connections().size(), 0, "guest listener removed")
	h.host_session.setup(h.host_transport, h.host_car_h, h.guest_car_h, "1", h.host_authority)
	assert_eq(h.host_car_h.ram_detected.get_connections().size(), 1, "host reconnect adds one listener")
	assert_eq(h.guest_car_h.ram_detected.get_connections().size(), 1, "guest reconnect adds one listener")
