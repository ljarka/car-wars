## T-024 loopback tests:
## 1) Adaptive degradation ladder over `LoopbackMatchTransport` (steps down on high RTT, caps
##    snapshot projectiles & rate on Host, shows degraded state, and recovers when link clears).
## 2) Long-haul 35-cycle soak test: connect -> MatchSession handshake -> match_start -> session
##    exchange -> rematch / disconnect cycles without leaks or stuck states.
extends TestCase

const AUTHORITY_SCRIPT: GDScript = preload("res://sim/authority.gd")


func test_loopback_degradation_steps_down_and_recovers() -> void:
	RealClock.set_virtual(true, 0.0)
	var pair: Array[MatchTransport] = LoopbackMatchTransport.create_pair(2401)
	var host_t: LoopbackMatchTransport = pair[0] as LoopbackMatchTransport
	var guest_t: LoopbackMatchTransport = pair[1] as LoopbackMatchTransport
	host_t.connect_pair()
	host_t.configure(110.0, 0.0, 0.0)
	guest_t.configure(110.0, 0.0, 0.0)

	var host_auth: Node = AUTHORITY_SCRIPT.new()
	var guest_auth: Node = AUTHORITY_SCRIPT.new()
	add_child(host_auth)
	add_child(guest_auth)

	var host_s: HostSession = HostSession.new()
	var guest_s: GuestSession = GuestSession.new()
	add_child(host_s)
	add_child(guest_s)
	host_s.setup(host_t, null, null, "deg1", host_auth)
	guest_s.setup(guest_t, null, null, "deg1", guest_auth)
	guest_s.apply_engine_time_scale = false

	var proj_writer: Callable = func(state: SnapshotState) -> void:
		for i: int in 14:
			var p: SnapshotState.Projectile = SnapshotState.Projectile.new()
			p.id = i + 1
			p.type = 1
			state.projectiles.append(p)
	host_auth.call("register_snapshot_writer", proj_writer)

	for _f: int in 450:
		RealClock.step_virtual_frame()
		host_s._physics_process(1.0 / 60.0)
		guest_s._physics_process(1.0 / 60.0)

	assert_true(guest_s.degradation.is_degraded(), "Guest degrades under ~220 ms RTT")
	assert_true(guest_s.degradation.effective_stage() >= 2, "Guest reached stage >= 2")
	assert_true(host_s.degradation.is_degraded(), "Host mirrored Guest degradation via link_quality")
	var newest: SnapshotState = guest_s.interpolator.newest()
	assert_true(newest != null and newest.projectiles.size() <= 8, "Host capped projectiles under degradation")

	host_t.configure(10.0, 0.0, 0.0)
	guest_t.configure(10.0, 0.0, 0.0)
	for _f: int in 1600:
		RealClock.step_virtual_frame()
		host_s._physics_process(1.0 / 60.0)
		guest_s._physics_process(1.0 / 60.0)

	assert_false(guest_s.degradation.is_degraded(), "Guest recovered to stage 0")
	assert_false(host_s.degradation.is_degraded(), "Host recovered to stage 0")
	var recovered: SnapshotState = guest_s.interpolator.newest()
	assert_true(recovered != null and recovered.projectiles.size() == 14, "Host restored full projectile cap")

	host_auth.call("unregister_snapshot_writer", proj_writer)
	host_s.teardown()
	guest_s.teardown()
	host_t.close()
	guest_t.close()
	host_s.queue_free()
	guest_s.queue_free()
	host_auth.queue_free()
	guest_auth.queue_free()


func test_soak_35_connect_match_rematch_cycles() -> void:
	RealClock.set_virtual(true, 0.0)
	var host_auth: Node = AUTHORITY_SCRIPT.new()
	var guest_auth: Node = AUTHORITY_SCRIPT.new()
	add_child(host_auth)
	add_child(guest_auth)

	var seen_match_ids: Dictionary = {}
	for cycle: int in 35:
		var pair: Array[MatchTransport] = LoopbackMatchTransport.create_pair(3000 + cycle)
		var host_t: LoopbackMatchTransport = pair[0] as LoopbackMatchTransport
		var guest_t: LoopbackMatchTransport = pair[1] as LoopbackMatchTransport
		host_t.connect_pair()
		host_t.configure(15.0, 5.0, 0.0)
		guest_t.configure(15.0, 5.0, 0.0)

		var host_ms: MatchSession = MatchSession.new()
		var guest_ms: MatchSession = MatchSession.new()
		add_child(host_ms)
		add_child(guest_ms)
		host_ms.auto_start = true
		guest_ms.auto_start = true
		var starts: Array[Dictionary] = []
		host_ms.match_starting.connect(func(m: Dictionary) -> void: starts.append(m))
		guest_ms.match_starting.connect(func(m: Dictionary) -> void: starts.append(m))

		host_ms.setup(host_t, true, VehicleRegistry.CRUSHER, ArenaRegistry.DESERT_CANYON, "Host")
		guest_ms.setup(guest_t, false, VehicleRegistry.INTERCEPTOR, ArenaRegistry.DESERT_CANYON, "Guest")
		for _t: int in 10:
			RealClock.step_virtual_frame()
			host_t.poll()
			guest_t.poll()
		assert_true(host_ms.lobby_complete and guest_ms.lobby_complete, "cycle %d handshake" % cycle)

		host_ms.set_ready(true)
		guest_ms.set_ready(true)
		for _t: int in 10:
			RealClock.step_virtual_frame()
			host_t.poll()
			guest_t.poll()
		assert_eq(starts.size(), 2, "cycle %d both peers got match_start" % cycle)
		var mid: String = str(starts[0]["match_id"])
		assert_false(seen_match_ids.has(mid), "cycle %d unique match_id" % cycle)
		seen_match_ids[mid] = true

		var host_s: HostSession = HostSession.new()
		var guest_s: GuestSession = GuestSession.new()
		add_child(host_s)
		add_child(guest_s)
		host_s.setup(host_t, null, null, mid, host_auth)
		guest_s.setup(guest_t, null, null, mid, guest_auth)
		guest_s.apply_engine_time_scale = false
		for _t: int in 15:
			RealClock.step_virtual_frame()
			host_s._physics_process(1.0 / 60.0)
			guest_s._physics_process(1.0 / 60.0)
		assert_true(host_s.snapshots_sent > 0 and guest_s.snapshots_received > 0, "cycle %d traffic" % cycle)

		if cycle % 2 == 1:
			starts.clear()
			host_ms.vote_rematch()
			guest_ms.vote_rematch()
			for _t: int in 10:
				RealClock.step_virtual_frame()
				host_t.poll()
				guest_t.poll()
			assert_eq(starts.size(), 2, "cycle %d rematch" % cycle)

		host_s.teardown()
		guest_s.teardown()
		host_ms.teardown()
		guest_ms.teardown()
		host_t.close()
		guest_t.close()
		host_s.queue_free()
		guest_s.queue_free()
		host_ms.queue_free()
		guest_ms.queue_free()
		assert_false(host_t.is_connected_peer(), "cycle %d host closed cleanly" % cycle)
		assert_false(guest_t.is_connected_peer(), "cycle %d guest closed cleanly" % cycle)
		assert_eq(host_t.pending_count(), 0, "cycle %d no leaked host packets" % cycle)
		assert_eq(guest_t.pending_count(), 0, "cycle %d no leaked guest packets" % cycle)

	assert_eq(seen_match_ids.size(), 35, "all 35 cycles had unique match_ids")
	host_auth.queue_free()
	guest_auth.queue_free()
