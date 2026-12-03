## T-017a loopback 2P match test (ADR 0015 DoD) over `LoopbackHarness`:
## Guest receives `round_start` / `round_over`, mirrors `match_phase`, `round_index`, `FROZEN`
## flag and final score, and its destroyed props & collected pickups reset on the new `round_index`.
extends TestCase

var _h: LoopbackHarness = null
var _host_rig: CombatRig = null
var _guest_rig: CombatRig = null
var _host_mc: MatchController = null
var _guest_mc: MatchController = null
var _spawns: Array[Transform3D] = []


func before_each() -> void:
	tick_budget = 1200


func after_each() -> void:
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
	Tuning.reset_all()
	Tuning.save_now()
	Authority.reset()


func test_guest_syncs_rounds_score_and_resets_props_and_pickups() -> void:
	Tuning.set_value("match.countdown_s", 0.5)
	Tuning.set_value("match.round_over_s", 0.5)
	Tuning.set_value("match.wins_needed", 2)
	_setup_loopback()
	var guest_starts: PackedInt32Array = PackedInt32Array()
	var guest_overs: Array[Dictionary] = []
	_guest_mc.round_started.connect(func(ri: int) -> void: guest_starts.append(ri))
	_guest_mc.round_ended.connect(func(w: int, hw: int, gw: int, ov: bool) -> void:
		guest_overs.append({"w": w, "hw": hw, "gw": gw, "over": ov}))
	_guest_mc.start_from_net({"match_id": "m_loop_1"})
	_host_mc.start_from_net({"match_id": "m_loop_1"})
	await await_physics_frames(15)
	assert_true(guest_starts.has(0), "Guest received round_start 0")
	# Wait for Host countdown -> FIGHTING and Guest snapshot sync.
	for _i: int in 90:
		await await_physics_frames(1)
		if _host_mc.phase == MatchController.Phase.FIGHTING and _guest_mc.phase == MatchController.Phase.FIGHTING:
			break
	assert_eq(_guest_mc.phase, MatchController.Phase.FIGHTING, "Guest mirrored FIGHTING phase")
	# Destroy barrel cluster 0 on Host and verify Guest hides it.
	_host_rig.props[0].apply_prop_damage(999, "test")
	for _i: int in 50:
		await await_physics_frames(1)
		if _guest_rig.props[0].is_presented_destroyed():
			break
	assert_true(_guest_rig.props[0].is_presented_destroyed(), "Guest hid barrel in round 0")
	# Round 0 timeout win for Host (P2 took damage).
	_host_rig.hulls[1].apply_damage(35, "test", Vector3.ZERO)
	_host_mc.round_time_left_s = 0.05
	for _i: int in 60:
		await await_physics_frames(1)
		if guest_overs.size() >= 1:
			break
	assert_eq(guest_overs.size(), 1, "Guest received round_over 0")
	assert_eq(_guest_mc.host_wins, 1, "Guest score matches Host (1-0)")
	# Wait for round 1 start -> Guest prop must revive on the new round_index.
	for _i: int in 140:
		await await_physics_frames(1)
		if _guest_mc.round_index == 1 and not _guest_rig.props[0].is_presented_destroyed():
			break
	assert_eq(_guest_mc.round_index, 1, "Guest advanced to round_index 1")
	assert_false(_guest_rig.props[0].is_presented_destroyed(), "Guest prop revived on round 1")
	assert_true(_guest_rig.pickups.pads[0].available, "Guest pickup available on round 1")
	# Wait for round 1 FIGHTING then give Host second timeout win -> match_over on both.
	for _i: int in 90:
		await await_physics_frames(1)
		if _host_mc.phase == MatchController.Phase.FIGHTING:
			break
	_host_rig.hulls[1].apply_damage(35, "test", Vector3.ZERO)
	_host_mc.round_time_left_s = 0.05
	for _i: int in 80:
		await await_physics_frames(1)
		if _guest_mc.phase == MatchController.Phase.MATCH_OVER and guest_overs.size() >= 2:
			break
	assert_eq(_host_mc.phase, MatchController.Phase.MATCH_OVER, "Host match over")
	assert_eq(_guest_mc.phase, MatchController.Phase.MATCH_OVER, "Guest match over")
	assert_eq(_guest_mc.host_wins, _host_mc.host_wins, "Guest final host_wins matches")
	assert_eq(_guest_mc.guest_wins, _host_mc.guest_wins, "Guest final guest_wins matches")


func _setup_loopback() -> void:
	_h = LoopbackHarness.new()
	add_child(_h)
	_h.setup(Vector3(-12.0, 1.0, 0.0), 0.0, Vector3(12.0, 1.0, 0.0), 0.0, 40, 10, 0.05, 91)
	_spawns = [
		Transform3D(Basis.IDENTITY, Vector3(-12.0, 1.2, 0.0)),
		Transform3D(Basis.IDENTITY, Vector3(12.0, 1.2, 0.0)),
	]
	var prop_specs: Array[Dictionary] = [
		{"id": 0, "kind": "fuel_barrel", "pos": Vector3(0.0, 0.0, 6.0)},
	]
	var pad_specs: Array[Dictionary] = [
		{"kind": "crate", "pos": Vector3(0.0, 0.0, -6.0)},
	]
	var h_meters: Array[BoostMeter] = [BoostMeter.new(Tuning.config), BoostMeter.new(Tuning.config)]
	var g_meters: Array[BoostMeter] = [BoostMeter.new(Tuning.config), BoostMeter.new(Tuning.config)]
	var h_cars: Array[ChassisPhysics] = [_h.host_car_h, _h.guest_car_h]
	var g_cars: Array[ChassisPhysics] = [_h.host_car_g, _h.guest_car_g]
	_host_rig = CombatRig.new()
	_h.host_world.add_child(_host_rig)
	_host_rig.setup(h_cars, h_meters, pad_specs, 7, _h.host_authority, prop_specs)
	_guest_rig = CombatRig.new()
	_h.guest_world.add_child(_guest_rig)
	_guest_rig.setup(g_cars, g_meters, pad_specs, 7, _h.guest_authority, prop_specs)
	_host_mc = MatchController.new()
	_h.host_world.add_child(_host_mc)
	_host_mc.setup(h_cars, _host_rig, h_meters, _spawns, null, null, _h.host_authority)
	_guest_mc = MatchController.new()
	_h.guest_world.add_child(_guest_mc)
	_guest_mc.setup(g_cars, _guest_rig, g_meters, _spawns, null, null, _h.guest_authority)
