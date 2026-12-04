## T-022 full 2P match over lossy loopback (80 ms RTT, 20 ms jitter, 5 % drop): MatchSession
## handshake (`hello` + `lobby_state`, Host-chosen arena), session tuning (Host `sim` diff applied
## in memory, `sim_config_hash` verified, overrides file untouched), a scripted Best-of-3 with
## identical round results on both sides, a Compactor grab on the Guest car, mirrored KO slow-mo,
## rematch with a fresh `match_id`, and protocol guards (wrong `sim_config_hash` -> reject, stale
## `event_seq` dropped, wrong-`match_id` snapshot dropped). Loopback is in-process, so the pure
## two-config session semantics live in `test_tuning_config.gd::test_session_config_and_restore`.
extends TestCase

var _h: LoopbackHarness = null
var _host_rig: CombatRig = null
var _guest_rig: CombatRig = null
var _host_mc: MatchController = null
var _guest_mc: MatchController = null
var _host_ms: MatchSession = null
var _guest_ms: MatchSession = null
var _host_overs: Array[Dictionary] = []
var _guest_overs: Array[Dictionary] = []
var _guest_starts: Array[Dictionary] = []


func before_each() -> void:
	tick_budget = 3600
	_host_overs.clear()
	_guest_overs.clear()
	_guest_starts.clear()
	Tuning.set_value("match.countdown_s", 0.5)
	Tuning.set_value("match.round_over_s", 0.5)
	Tuning.set_value("match.wins_needed", 2)


func after_each() -> void:
	for ms: MatchSession in [_host_ms, _guest_ms]:
		if ms != null and is_instance_valid(ms):
			ms.teardown()
			ms.queue_free()
	_host_ms = null
	_guest_ms = null
	for mc: MatchController in [_host_mc, _guest_mc]:
		if mc != null and is_instance_valid(mc):
			mc.teardown()
			mc.queue_free()
	_host_mc = null
	_guest_mc = null
	for rig: CombatRig in [_host_rig, _guest_rig]:
		if rig != null and is_instance_valid(rig):
			rig.teardown()
			rig.queue_free()
	_host_rig = null
	_guest_rig = null
	if _h != null:
		_h.teardown()
		_h.queue_free()
		_h = null
	SlowMoDirector.cancel(&"test")
	SlowMoDirector.bind_authority(Authority)
	Tuning.reset_all()
	Tuning.save_now()
	Authority.reset()
	Engine.time_scale = 1.0


func test_full_match_handshake_tuning_and_rematch() -> void:
	_setup(["crusher", "prototype"])
	# Host sim override travels as tuning_diff; flush so the file is stable for the guest check.
	Tuning.set_value("weapons.compactor_damage", 50.0)
	Tuning.save_now()
	var file_before: String = FileAccess.get_file_as_string("user://tuning_overrides.json")
	for _i: int in 60:
		await await_physics_frames(1)
		if _host_ms.lobby_complete and _guest_ms.lobby_complete:
			break
	assert_true(_host_ms.lobby_complete and _guest_ms.lobby_complete, "hello + lobby handshake done")
	assert_eq(_guest_ms.peer_car, "crusher", "Guest learned the Host car")
	assert_eq(_guest_ms.arena_id, ArenaRegistry.DESERT_CANYON, "Guest adopted the Host arena")
	var msg: Dictionary = _host_ms.start_match()
	assert_false(msg.is_empty(), "Host started the match")
	for _i: int in 60:
		await await_physics_frames(1)
		if _guest_ms.match_id != "":
			break
	assert_eq(_guest_ms.match_id, str(msg["match_id"]), "Guest accepted match_start")
	assert_eq(Tuning.get_float("weapons.compactor_damage"), 50.0, "session tuning applied")
	assert_true(Tuning.config.in_session(), "sim locked for the session")
	assert_eq(FileAccess.get_file_as_string("user://tuning_overrides.json"), file_before,
		"guest session wrote nothing to the overrides file")
	_guest_mc.start_from_net(msg)
	_host_mc.start_from_net(msg)
	await _wait_fighting()
	# Props identical: Host destroys barrel 0, Guest hides it.
	_host_rig.props[0].apply_prop_damage(999, "test")
	for _i: int in 50:
		await await_physics_frames(1)
		if _guest_rig.props[0].is_presented_destroyed():
			break
	assert_true(_guest_rig.props[0].is_presented_destroyed(), "Guest barrel destroyed too")
	# Compactor grab on the Guest car (Host Crusher), damage lands with the session tuning.
	_reposition()
	await await_physics_frames(90)
	_host_rig.loadouts[0].add_charges(1)
	var press := PlayerInput.new()
	press.special_counter = 1
	_host_rig.step_slot(0, press, PlayerInput.new(), 1.0 / 60.0)
	assert_true(_host_rig.specials[0].is_busy(), "Host Crusher grabbed the Guest car")
	var hp_before: int = _host_rig.hulls[1].hp
	await await_physics_frames(80)
	assert_true(_host_rig.hulls[1].hp < hp_before, "Compactor crush damaged the Guest car")
	# Wait out the post-eject invulnerability before the KO.
	await await_physics_frames(150)
	# KO -> Takedown slow-mo mirrored on the Guest, round 0 to the Host.
	SlowMoDirector.bind_authority(_h.host_authority)
	_host_rig.hulls[1].apply_damage(9999, "test")
	var ko: float = Tuning.get_float("slowmo.ko_scale")
	var mirrored: bool = false
	for _i: int in 90:
		await await_process_frames(1)
		if absf(_h.guest_session.synced_time_scale - ko) < 0.011:
			mirrored = true
			break
	assert_true(mirrored, "Guest mirrors the KO Takedown scale")
	for _i: int in 240:
		await await_physics_frames(1)
		if _guest_overs.size() >= 1:
			break
	assert_eq(_guest_overs.size(), 1, "Guest received round_over 0")
	if not _guest_overs.is_empty():
		assert_eq(int(_guest_overs[0]["w"]), 0, "round 0 winner = Host on both")
	# Round 1: timeout win -> match over 2-0 with identical results.
	await _wait_fighting()
	_host_rig.hulls[1].apply_damage(35, "test", Vector3.ZERO)
	_host_mc.round_time_left_s = 0.05
	for _i: int in 120:
		await await_physics_frames(1)
		if _guest_mc.phase == MatchController.Phase.MATCH_OVER and _guest_overs.size() >= 2:
			break
	assert_eq(_host_mc.phase, MatchController.Phase.MATCH_OVER, "Host match over")
	assert_eq(_guest_mc.phase, MatchController.Phase.MATCH_OVER, "Guest match over")
	assert_eq(_guest_overs, _host_overs, "identical round results on both sides")
	assert_eq(_guest_mc.host_wins, 2, "final score 2-0")
	assert_eq(_guest_rig.hulls[1].hp, _host_rig.hulls[1].hp, "Guest HP matches Host at match end")
	# Rematch: both vote -> fresh match_id, session stays locked.
	_host_ms.vote_rematch()
	_guest_ms.vote_rematch()
	for _i: int in 60:
		await await_physics_frames(1)
		if not _host_ms._started:
			break
	var msg2: Dictionary = _host_ms.start_match()
	assert_false(msg2.is_empty(), "Host started the rematch")
	assert_true(str(msg2["match_id"]) != str(msg["match_id"]), "rematch uses a fresh match_id")
	for _i: int in 60:
		await await_physics_frames(1)
		if _guest_ms.match_id == str(msg2["match_id"]):
			break
	assert_eq(_guest_ms.match_id, str(msg2["match_id"]), "Guest accepted the rematch")
	_host_ms.teardown()
	_guest_ms.teardown()
	assert_false(Tuning.config.in_session(), "teardown ended the session")


func test_protocol_guards_reject_stale_and_foreign() -> void:
	_setup(["prototype", "prototype"])
	for _i: int in 60:
		await await_physics_frames(1)
		if _host_ms.lobby_complete and _guest_ms.lobby_complete:
			break
	# Wrong sim_config_hash -> Guest rejects and stays out of session.
	var rejects: Array[String] = []
	_guest_ms.rejected.connect(func(r: String) -> void: rejects.append(r))
	_h.host_transport.send_reliable(NetCodecReliable.encode_match_start(
		NetCodecReliable.random_match_id(), ArenaRegistry.DESERT_CANYON, "prototype", "prototype",
		7, {}, "deadbeef_wrong_hash"))
	for _i: int in 60:
		await await_physics_frames(1)
		if not rejects.is_empty():
			break
	assert_eq(rejects, ["incompatible_session_tuning"], "wrong session hash rejected")
	assert_false(Tuning.config.in_session(), "no session after a rejected match_start")
	# Stale event_seq: the same envelope delivered twice is dropped the second time.
	var env_box: Array[Dictionary] = []
	_h.host_authority.envelope_emitted.connect(func(e: Dictionary) -> void: env_box.append(e))
	_h.host_authority.emit(&"boost_denied", {"player_slot": 0})
	assert_false(env_box.is_empty(), "Host emitted an envelope")
	var env: Dictionary = env_box[0]
	assert_true(_h.guest_authority.deliver_remote(env), "first delivery accepted")
	assert_false(_h.guest_authority.deliver_remote(env), "stale event_seq dropped")
	# Wrong match_id_hash snapshot never moves the Guest car.
	var pos_before: Vector3 = _h.guest_car_g.global_position
	var snap := SnapshotState.new()
	snap.match_id_hash = _h.guest_session.match_id_hash ^ 0x7FFFFFFF
	snap.snapshot_seq = 999999
	snap.sim_tick = 999999
	for s: int in 2:
		var c := SnapshotState.Car.new()
		c.position = Vector3(500.0, 500.0, 500.0)
		snap.cars.append(c)
	_h.host_transport.send_fast(NetCodecSnapshot.encode(snap))
	await await_physics_frames(30)
	assert_true(_h.guest_car_g.global_position.distance_to(pos_before) < 1.0,
		"foreign match_id snapshot dropped")


func _setup(ids: Array[String]) -> void:
	_h = LoopbackHarness.new()
	_h.vehicle_ids = ids
	add_child(_h)
	_h.setup(Vector3(-4.0, 1.4, 0.0), -90.0, Vector3(4.0, 1.4, 0.0), 90.0, 40, 10, 0.05, 53)
	var props: Array[Dictionary] = [{"id": 0, "kind": "fuel_barrel", "pos": Vector3(0.0, 0.0, 6.0)}]
	var pads: Array[Dictionary] = [{"kind": "crate", "pos": Vector3(0.0, 0.0, -6.0)}]
	_host_rig = _make_rig(_h.host_world, [_h.host_car_h, _h.guest_car_h], _h.host_authority, props, pads)
	_guest_rig = _make_rig(_h.guest_world, [_h.host_car_g, _h.guest_car_g], _h.guest_authority, props, pads)
	_h.host_session.guest_input_applied.connect(
			func(inp: PlayerInput, prev: PlayerInput, dt: float) -> void: _host_rig.step_slot(1, inp, prev, dt))
	var spawns: Array[Transform3D] = [
		Transform3D(Basis.IDENTITY, Vector3(-4.0, 1.2, 0.0)),
		Transform3D(Basis.IDENTITY, Vector3(4.0, 1.2, 0.0)),
	]
	_host_mc = _make_mc(_h.host_world, [_h.host_car_h, _h.guest_car_h], _host_rig, spawns, _h.host_authority)
	_guest_mc = _make_mc(_h.guest_world, [_h.host_car_g, _h.guest_car_g], _guest_rig, spawns, _h.guest_authority)
	_host_mc.round_ended.connect(func(w: int, hw: int, gw: int, ov: bool) -> void:
		_host_overs.append({"w": w, "hw": hw, "gw": gw, "over": ov}))
	_guest_mc.round_ended.connect(func(w: int, hw: int, gw: int, ov: bool) -> void:
		_guest_overs.append({"w": w, "hw": hw, "gw": gw, "over": ov}))
	_host_ms = MatchSession.new()
	add_child(_host_ms)
	_guest_ms = MatchSession.new()
	add_child(_guest_ms)
	_host_ms.setup(_h.host_transport, true, ids[0], ArenaRegistry.DESERT_CANYON, "Host")
	_guest_ms.setup(_h.guest_transport, false, ids[1], ArenaRegistry.ROOFTOP_HELIPAD, "Guest")
	_guest_ms.match_starting.connect(func(m: Dictionary) -> void: _guest_starts.append(m))


func _make_rig(world: Node3D, cars: Array[ChassisPhysics], auth: Node,
		props: Array[Dictionary], pads: Array[Dictionary]) -> CombatRig:
	var rig := CombatRig.new()
	world.add_child(rig)
	rig.setup(cars, [BoostMeter.new(Tuning.config), BoostMeter.new(Tuning.config)], pads, 5, auth, props)
	return rig


func _make_mc(world: Node3D, cars: Array[ChassisPhysics], rig: CombatRig,
		spawns: Array[Transform3D], auth: Node) -> MatchController:
	var mc := MatchController.new()
	world.add_child(mc)
	mc.setup(cars, rig, [BoostMeter.new(Tuning.config), BoostMeter.new(Tuning.config)], spawns, null, null, auth)
	return mc


func _wait_fighting() -> void:
	for _i: int in 120:
		await await_physics_frames(1)
		if _host_mc.phase == MatchController.Phase.FIGHTING and _guest_mc.phase == MatchController.Phase.FIGHTING:
			return
	assert_eq(_guest_mc.phase, MatchController.Phase.FIGHTING, "Guest mirrored FIGHTING")


func _reposition() -> void:
	var host: ChassisPhysics = _h.host_car_h
	var guest: ChassisPhysics = _h.guest_car_h
	guest.linear_velocity = Vector3.ZERO
	guest.angular_velocity = Vector3.ZERO
	var fwd: Vector3 = -host.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var pos: Vector3 = host.global_position + fwd * 6.5 + Vector3(0.0, 0.2, 0.0)
	guest.global_transform = Transform3D.IDENTITY.looking_at(-fwd, Vector3.UP).translated(pos)
	_h.host_session.apply_external_impulse(1, Vector3.ZERO)
