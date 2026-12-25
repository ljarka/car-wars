## T-059 co-op over a lossy loopback (80 ms RTT, 5 % drop): 4 cars, the players in slots 0 / 1 and
## bots in 2 / 3. The Guest sees both bots where the Host has them with the same HP; the players
## cannot hurt each other; a wrecked player stays down without ending the round; wrecking both
## bots wins it for both phones; a bot Crusher's grab is shown by the right car.
extends TestCase

const POS: Array[Vector3] = [Vector3(-3, 1.4, 0), Vector3(3, 1.4, 0), Vector3(-3, 1.4, -30), Vector3(3, 1.4, -30)]
const IDS: PackedStringArray = ["prototype", "viper", "crusher", "crusher"]

var _h: LoopbackHarness = null
var _rigs: Array[CombatRig] = []  # Host, Guest
var _mcs: Array[MatchController] = []
var _cars: Array[Array] = [[], []]
var _results: Array[Array] = [[], []]


func before_each() -> void:
	tick_budget = 2400
	Tuning.set_value("match.countdown_s", 0.5)
	Tuning.set_value("match.round_over_s", 0.5)
	_h = LoopbackHarness.new()
	_h.vehicle_ids = [IDS[0], IDS[1]]
	add_child(_h)
	_h.setup(POS[0], 0.0, POS[1], 0.0, 40, 10, 0.05, 29)
	_cars = [[_h.host_car_h, _h.guest_car_h], [_h.host_car_g, _h.guest_car_g]]
	_results = [[], []]
	var spawns: Array[Transform3D] = []
	for p: Vector3 in POS:
		spawns.append(Transform3D(Basis.IDENTITY if p.z == 0.0 else Basis(Vector3.UP, PI), p))
	for side: int in 2:
		var world: Node3D = [_h.host_world, _h.guest_world][side]
		var auth: Node = [_h.host_authority, _h.guest_authority][side]
		var meters: Array[BoostMeter] = []
		for slot: int in 4:
			if slot >= 2:
				_cars[side].append(ChassisFixture.spawn_car(world, POS[slot], 180.0, IDS[slot]))
			meters.append(BoostMeter.new(Tuning.config))
		var cars: Array[ChassisPhysics] = []
		cars.assign(_cars[side])
		var rig := CombatRig.new()
		world.add_child(rig)
		rig.setup(cars, meters, [], 5, auth, [])
		_rigs.append(rig)
		var mc := MatchController.new()
		world.add_child(mc)
		mc.setup(cars, rig, meters, spawns, null, null, auth)
		mc.round_ended.connect(func(w: int, hw: int, gw: int, _o: bool) -> void:
			_results[side].append([w, hw, gw]))
		_mcs.append(mc)
	for slot: int in [2, 3]:
		_h.host_session.add_bot_car(_cars[0][slot], BoostMeter.new(Tuning.config))
		_h.guest_session.add_remote_car(slot, _cars[1][slot])
	_h.host_session.guest_alive = _rigs[0].hulls[1].is_alive


func after_each() -> void:
	for mc: MatchController in _mcs:
		mc.teardown()
	for rig: CombatRig in _rigs:
		rig.teardown()
	_mcs.clear()
	_rigs.clear()
	_h.teardown()
	_h.queue_free()
	SlowMoDirector.cancel(&"test")
	Tuning.reset_all()
	Tuning.save_now()
	Authority.reset()
	Engine.time_scale = 1.0


func test_round_of_two_players_against_two_bots() -> void:
	await _start()
	var host: CombatRig = _rigs[0]
	# A driving bot is a puppet at the same place on the Guest.
	var bot: ChassisPhysics = _cars[0][2]
	for _i: int in 60:
		ChassisFixture.drive(bot, 0.6)
		await await_physics_frames(1)
	ChassisFixture.drive(bot, 0.0)
	await await_physics_frames(90)
	assert_true(bot.global_position.distance_to(POS[2]) > 3.0, "the bot drove")
	for slot: int in 4:
		var err: float = (_cars[0][slot] as Node3D).global_position.distance_to((_cars[1][slot] as Node3D).global_position)
		assert_true(err < 0.8, "slot %d in the same place on both phones (%.2f m)" % [slot, err])
	# No friendly fire: blast, ram and Machine Gun of the partner.
	host.pool.blast(POS[1], 5.0, 30, "test", 0.0, 0)
	host.hulls[1]._on_ram_detected(_cars[0][0], 20.0, 25.0)
	assert_eq(host.hulls[1].hp, host.hulls[1].max_hp, "the partner is never hurt")
	host.pool.blast(POS[1], 5.0, 30, "test", 0.0, 2)
	assert_true(host.hulls[1].hp < host.hulls[1].max_hp, "a bot's blast hurts")
	host.hulls[3].apply_damage(20, "test")
	await await_physics_frames(40)
	for slot: int in 4:
		assert_eq(_rigs[1].hulls[slot].hp, host.hulls[slot].hp, "slot %d HP replicated" % slot)
	# One player down: the round goes on, the wreck neither drives nor heals.
	host.hulls[1].apply_damage(9999, "test")
	assert_eq(host.hulls[1].heal(50), 0, "a wreck cannot be repaired")
	var at: Vector3 = _h.guest_car_h.global_position
	for _i: int in 150:
		_h.set_guest_input(1.0)
		await await_physics_frames(1)
	assert_true(_h.guest_car_h.global_position.distance_to(at) < 3.0, "a wreck does not obey the lever")
	assert_eq(_results, [[], []], "the round goes on for the partner")
	assert_false(_rigs[1].hulls[1].is_alive(), "Guest knows it is down")
	# Both bots down = the players' team wins on both phones.
	host.hulls[2].apply_damage(9999, "test")
	await await_physics_frames(60)
	assert_eq(_results[0], [], "one bot left")
	host.hulls[3].apply_damage(9999, "test")
	for _i: int in 240:
		await await_physics_frames(1)
		if not _results[1].is_empty():
			break
	assert_eq(_results, [[[0, 1, 0]], [[0, 1, 0]]], "players win the round on both phones")
	for _i: int in 240:
		await await_physics_frames(1)
		if _rigs[1].hulls[1].is_alive() and _mcs[1].phase == MatchController.Phase.FIGHTING:
			break
	assert_eq(_rigs[1].hulls[1].hp, _rigs[1].hulls[1].max_hp, "everybody is back next round")


func test_bot_compactor_grab_is_shown_by_the_right_car() -> void:
	await _start()
	var jaws: ChassisPhysics = _cars[0][3]
	jaws.global_transform = Transform3D(Basis.IDENTITY, POS[1] + Vector3(0, 0.1, 6.5))
	await await_physics_frames(30)
	_rigs[0].loadouts[3].add_charges(1)
	var press := PlayerInput.new()
	press.special_counter = 1
	_rigs[0].step_slot(3, press, PlayerInput.new(), 1.0 / 60.0)
	assert_true(_rigs[0].specials[3].is_busy(), "bot 2 grabbed the Guest")
	assert_false(_rigs[0].hulls[0].exclusive_source != "", "its partner is free")
	var seen: bool = false
	for _i: int in 60:
		await await_physics_frames(1)
		seen = seen or _rigs[1].specials[3]._attached == 1
		assert_eq(_rigs[1].specials[2]._attached, -1, "the other bot Crusher holds nobody")
	assert_true(seen, "the Guest shows the grab on bot 2")


func _start() -> void:
	_mcs[0].start_from_net({"match_id": "1"})
	_mcs[1].start_from_net({"match_id": "1"})
	for _i: int in 180:
		await await_physics_frames(1)
		if _mcs[0].phase == MatchController.Phase.FIGHTING and _mcs[1].phase == MatchController.Phase.FIGHTING:
			break
	assert_eq(_mcs[1].phase, MatchController.Phase.FIGHTING, "Guest mirrored FIGHTING")
	await await_physics_frames(20)
