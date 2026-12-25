## T-059 co-op rules without a match: teams / allies / targets / spawns (`Teams`), the lobby mode on
## the wire (`LobbyMode`, `match_start.bots` checks), 4-car snapshots, and the Lobby session
## replicating the mode and picking the bots' cars.
extends TestCase

var _nodes: Array[Node] = []


func after_each() -> void:
	for n: Node in _nodes:
		if n is MatchSession:
			(n as MatchSession).teardown()
		n.queue_free()
	_nodes.clear()
	Tuning.reset_all()
	Tuning.save_now()
	Authority.reset()


func test_teams_and_allies() -> void:
	assert_eq([Teams.team_of(0, 2), Teams.team_of(1, 2)], [0, 1], "duel: every slot is a team")
	assert_eq(range(4).map(func(s: int) -> int: return Teams.team_of(s, 4)), [0, 0, 1, 1], "co-op teams")
	assert_false(Teams.are_allies(0, 1, 2), "duel: no allies")
	assert_true(Teams.are_allies(0, 1, 4) and Teams.are_allies(2, 3, 4), "co-op allies")
	assert_false(Teams.are_allies(1, 2, 4) or Teams.are_allies(0, 0, 4) or Teams.are_allies(-1, 0, 4),
			"enemies, oneself and nobody are not allies")
	assert_eq([Teams.ally_slot(0, 4), Teams.ally_slot(1, 4), Teams.ally_slot(2, 4), Teams.ally_slot(0, 2)],
			[1, 0, -1, -1], "partner of a player")


func test_targets_and_team_hp() -> void:
	var cars: Array[ChassisPhysics] = []
	var hulls: Array[DamageHull] = []
	# Facing -Z: slot 2 is right behind the player, slot 3 farther away but in front.
	for pos: Vector3 in [Vector3.ZERO, Vector3(3, 1, 0), Vector3(0, 1, 12), Vector3(0, 1, -20)]:
		var car: ChassisPhysics = ChassisFixture.spawn_car(self, pos)
		var hull := DamageHull.new()
		hull.max_hp = 100
		hull.hp = 100
		cars.append(car)
		hulls.append(hull)
		_nodes.append_array([car, hull])
	assert_eq(Teams.aim_target(0, cars, hulls), 3, "weapons prefer the enemy in front")
	assert_eq(Teams.nearest_enemy(0, cars, hulls), 2, "nearest enemy, never the partner")
	hulls[3].hp = 0
	assert_eq(Teams.aim_target(0, cars, hulls), 2, "a wreck is no target")
	hulls[2].hp = 40
	assert_eq(Teams.team_hp(1, hulls), Vector2i(40, 200), "bots' HP summed")
	hulls[2].hp = 0
	assert_eq(Teams.aim_target(0, cars, hulls), -1, "no enemy left")
	assert_eq(Teams.nearest_enemy(2, cars, hulls), 0, "a bot hunts players")
	assert_eq(Teams.nearest_enemy(3, cars, hulls, 1), 1, "a bot keeps its target")


func test_coop_spawn_points() -> void:
	var base: Array[Transform3D] = [Transform3D(Basis(Vector3.UP, PI), Vector3(0, 1, -40)),
			Transform3D(Basis.IDENTITY, Vector3(0, 1, 40))]
	assert_eq(Teams.spawn_points(base, 2), base, "a duel keeps the arena's spawns")
	var spots: Array[Transform3D] = Teams.spawn_points(base, 4)
	assert_near(spots[0].origin.distance_to(spots[1].origin), 2.0 * Teams.SPAWN_SIDE_M, 0.01, "side by side")
	assert_near(spots[0].origin.z, -40.0, 0.01, "players on the Host's spawn")
	assert_near(spots[3].origin.z, 40.0, 0.01, "bots on the Guest's spawn")


func test_mode_wire_and_bot_cars() -> void:
	var mode := LobbyMode.new()
	assert_eq(mode.bot_cars("viper", "crusher", 1).size(), 0, "a duel has no bots")
	mode.coop = true
	mode.difficulty = BotBrain.Difficulty.HARD
	var copy := LobbyMode.new()
	copy.read(mode.to_wire())
	assert_true(copy.coop and copy.difficulty == BotBrain.Difficulty.HARD, "mode round trip")
	copy.read({"bot_level": 99})
	assert_eq([copy.coop, copy.difficulty], [false, 2], "missing = duel, level clamped")
	for s: int in 20:
		var bots: PackedStringArray = mode.bot_cars("viper", "crusher", s)
		assert_true(LobbyMode.valid_bots(Array(bots)), "bots %s are valid" % str(bots))
		assert_true(bots[0] != bots[1] and not bots.has("viper") and not bots.has("crusher"), "distinct cars")
	for bad: Variant in [null, "viper", [], ["viper"], ["viper", "nope"], ["viper", 3], ["viper", "viper", "viper"]]:
		assert_false(LobbyMode.valid_bots(bad), "rejects %s" % str(bad))


func test_four_car_snapshot() -> void:
	var s := SnapshotState.new()
	s.resize_cars(4)
	for i: int in 4:
		s.cars[i].position = Vector3(i, 1.0, -i)
		s.cars[i].hp = 10 * i
	s.set_flag(1, SnapshotState.Flag.GRABBED_IN_COMPACTOR, true)
	s.set_grabber(1, 3)
	var bytes: PackedByteArray = NetCodecSnapshot.encode(s)
	assert_eq(bytes.size(), 33 + 4 * 47 + 1, "4 cars, no projectiles")
	var d: SnapshotState = NetCodecSnapshot.decode(bytes)
	assert_eq(d.cars.size(), 4, "4 cars decoded")
	assert_eq([d.cars[3].hp, d.grabber(1)], [30, 3], "bot HP and grabber slot")
	assert_true(d.has_flag(1, SnapshotState.Flag.GRABBED_IN_COMPACTOR), "flag kept beside the slot bits")
	for cut: int in [1, 40, 100]:
		assert_true(NetCodecSnapshot.decode(bytes.slice(0, bytes.size() - cut)) == null, "truncated by %d" % cut)


func test_lobby_replicates_mode_and_starts_with_bots() -> void:
	var pair: Array[MatchTransport] = LoopbackMatchTransport.create_pair(7)
	pair[0].configure(10, 0, 0.0)
	pair[1].configure(10, 0, 0.0)
	pair[0].connect_pair()
	var host := MatchSession.new()
	var guest := MatchSession.new()
	for ms: MatchSession in [host, guest]:
		add_child(ms)
		_nodes.append(ms)
	host.setup(pair[0], true, VehicleRegistry.CRUSHER, ArenaRegistry.SCRAPYARD_RING, "Host")
	guest.setup(pair[1], false, VehicleRegistry.VIPER, ArenaRegistry.DESERT_CANYON, "Guest")
	var starts: Array[Dictionary] = []
	guest.match_starting.connect(func(m: Dictionary) -> void: starts.append(m))
	await _pump(pair, 30)
	host.mode.coop = true
	host.mode.difficulty = BotBrain.Difficulty.EASY
	host.set_arena(ArenaRegistry.ROOFTOP_HELIPAD)
	await _pump(pair, 20)
	assert_true(guest.mode.coop, "Guest sees the co-op mode")
	assert_eq(guest.mode.difficulty, BotBrain.Difficulty.EASY, "and the bots' level")
	var msg: Dictionary = host.start_match()
	await _pump(pair, 20)
	assert_eq(starts.size(), 1, "Guest accepted match_start")
	if not starts.is_empty():
		assert_eq(LobbyMode.bots_of(starts[0]), LobbyMode.bots_of(msg), "same bots on both phones")
		assert_eq(LobbyMode.bots_of(msg).size(), 2, "two bots")
	pair[0].close()
	pair[1].close()


func _pump(pair: Array[MatchTransport], frames: int) -> void:
	for _i: int in frames:
		pair[0].poll()
		pair[1].poll()
		await await_process_frames(1)
