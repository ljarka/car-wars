## T-022 real-socket LAN integration (localhost ENet, wall clock): the full `MatchSession`
## handshake (`hello` + `lobby_state`), Host-chosen arena, `match_start` session tuning, one KO
## round with identical results on both sides, and a rematch with a fresh `match_id` — all over
## the real `LanMatchTransport` reliable channel, not loopback. Match physics parity under loss is
## covered by `tests/sim/test_multiplayer_match.gd`; this proves the control protocol on real sockets.
extends TestCase

const AUTHORITY_SCRIPT: String = "res://sim/authority.gd"

var _host_world: Node3D = null
var _guest_world: Node3D = null
var _host_auth: Node = null
var _guest_auth: Node = null
var _host_lan: LanMatchTransport = null
var _guest_lan: LanMatchTransport = null
var _host_ms: MatchSession = null
var _guest_ms: MatchSession = null
var _host_session: HostSession = null
var _guest_session: GuestSession = null
var _host_mc: MatchController = null
var _guest_mc: MatchController = null
var _host_rig: CombatRig = null
var _guest_rig: CombatRig = null
var _host_rig_cars: Array[ChassisPhysics] = []
var _guest_rig_cars: Array[ChassisPhysics] = []
var _host_overs: Array[Dictionary] = []
var _guest_overs: Array[Dictionary] = []


func after_each() -> void:
	for ms: MatchSession in [_host_ms, _guest_ms]:
		if ms != null and is_instance_valid(ms):
			ms.teardown()
			ms.queue_free()
	_host_ms = null
	_guest_ms = null
	for s: Node in [_host_session, _guest_session]:
		if s != null and is_instance_valid(s):
			s.call("teardown")
			s.queue_free()
	_host_session = null
	_guest_session = null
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
	if _host_lan != null:
		_host_lan.close()
		_host_lan = null
	if _guest_lan != null:
		_guest_lan.close()
		_guest_lan = null
	for w: Node3D in [_host_world, _guest_world]:
		if w != null and is_instance_valid(w): w.queue_free()
	_host_world = null
	_guest_world = null
	for a: Node in [_host_auth, _guest_auth]:
		if a != null and is_instance_valid(a): a.queue_free()
	_host_auth = null
	_guest_auth = null
	Tuning.reset_all()
	Tuning.save_now()
	Engine.time_scale = 1.0


func test_lan_handshake_match_and_rematch() -> void:
	Tuning.set_value("match.countdown_s", 0.3)
	Tuning.set_value("match.round_over_s", 0.3)
	Tuning.set_value("match.wins_needed", 1)
	_build_worlds()
	_host_lan = LanMatchTransport.new(3000, 8000)
	assert_eq(_host_lan.host(0), OK, "LAN host bound an ephemeral port")
	_guest_lan = LanMatchTransport.new(3000, 8000)
	assert_eq(_guest_lan.join("127.0.0.1", _host_lan.bound_port), OK, "guest joined by IP")
	# Sessions poll the real transports and drive the cars (host authority / guest prediction).
	_host_session = HostSession.new()
	add_child(_host_session)
	_guest_session = GuestSession.new()
	add_child(_guest_session)
	_guest_session.apply_engine_time_scale = false
	_host_session.setup(_host_lan, _host_rig_cars[0], _host_rig_cars[1], "1", _host_auth,
		BoostMeter.new(Tuning.config), BoostMeter.new(Tuning.config))
	_guest_session.setup(_guest_lan, _guest_rig_cars[0], _guest_rig_cars[1], "1", _guest_auth)
	_host_ms = MatchSession.new()
	add_child(_host_ms)
	_guest_ms = MatchSession.new()
	add_child(_guest_ms)
	_host_ms.setup(_host_lan, true, "prototype", ArenaRegistry.SCRAPYARD_RING, "Host")
	_guest_ms.setup(_guest_lan, false, "prototype", ArenaRegistry.DESERT_CANYON, "Guest")
	for _i: int in 120:
		await await_process_frames(1)
		if _host_ms.lobby_complete and _guest_ms.lobby_complete:
			break
	assert_true(_host_ms.lobby_complete and _guest_ms.lobby_complete, "LAN hello + lobby handshake")
	assert_eq(_guest_ms.arena_id, ArenaRegistry.SCRAPYARD_RING, "Guest adopted Host arena over LAN")
	Tuning.set_value("weapons.compactor_damage", 50.0)
	Tuning.save_now()
	var msg: Dictionary = _host_ms.start_match()
	assert_false(msg.is_empty(), "Host started match over LAN")
	for _i: int in 120:
		await await_process_frames(1)
		if _guest_ms.match_id != "":
			break
	assert_eq(_guest_ms.match_id, str(msg["match_id"]), "Guest accepted match_start over LAN")
	assert_eq(Tuning.get_float("weapons.compactor_damage"), 50.0, "session tuning applied over LAN")
	_guest_mc.start_from_net(msg)
	_host_mc.start_from_net(msg)
	for _i: int in 120:
		await await_process_frames(1)
		if _host_mc.phase == MatchController.Phase.FIGHTING and _guest_mc.phase == MatchController.Phase.FIGHTING:
			break
	assert_eq(_guest_mc.phase, MatchController.Phase.FIGHTING, "Guest mirrored FIGHTING over LAN")
	_host_rig.hulls[1].apply_damage(9999, "test")
	for _i: int in 240:
		await await_process_frames(1)
		if _guest_mc.phase == MatchController.Phase.MATCH_OVER and not _guest_overs.is_empty():
			break
	assert_eq(_guest_mc.phase, MatchController.Phase.MATCH_OVER, "Guest match over over LAN")
	assert_eq(_guest_overs, _host_overs, "identical round results over LAN")
	_host_ms.vote_rematch()
	_guest_ms.vote_rematch()
	for _i: int in 120:
		await await_process_frames(1)
		if not _host_ms._started:
			break
	var msg2: Dictionary = _host_ms.start_match()
	assert_true(str(msg2["match_id"]) != str(msg["match_id"]), "rematch fresh match_id over LAN")


func test_net_link_keepalive_survives_idle_lobby() -> void:
	Tuning.set_value("net.stall_timeout_ms", 1000)
	Tuning.set_value("net.end_timeout_ms", 3000)
	var host_link := NetLink.new()
	var guest_link := NetLink.new()
	add_child(host_link)
	add_child(guest_link)
	var ok: Dictionary = host_link.host("Host", 0)
	assert_true(bool(ok["lan"]), "LAN host listening")
	assert_true(guest_link.join_lan("127.0.0.1", host_link.lan.bound_port), "guest joining")
	var deadline: int = RealClock.now_ms() + 3000
	while RealClock.now_ms() < deadline and (host_link.transport == null or guest_link.transport == null):
		await await_process_frames(1)
	assert_true(host_link.transport != null and guest_link.transport != null, "both links adopted LAN")
	var idle_until: int = RealClock.now_ms() + 3500
	while RealClock.now_ms() < idle_until:
		await await_process_frames(1)
	assert_true(host_link.transport.is_connected_peer(), "Host stayed connected past end_timeout_ms")
	assert_true(guest_link.transport.is_connected_peer(), "Guest stayed connected past end_timeout_ms")
	assert_eq((host_link.transport as LanMatchTransport).fsm.state, ConnectionFsm.State.CONNECTED, "Host FSM CONNECTED")
	assert_eq((guest_link.transport as LanMatchTransport).fsm.state, ConnectionFsm.State.CONNECTED, "Guest FSM CONNECTED")
	host_link.close()
	guest_link.close()
	host_link.queue_free()
	guest_link.queue_free()
	await await_process_frames(2)


func test_host_finishing_pick_second_enters_battle_not_lobby() -> void:
	var pair: Array[MatchTransport] = LoopbackMatchTransport.create_pair(9)
	pair[0].connect_pair()
	_guest_ms = MatchSession.new()
	add_child(_guest_ms)
	_guest_ms.setup(pair[1], false, VehicleRegistry.VIPER, ArenaRegistry.DESERT_CANYON, "Guest")
	var lobby: WirelessLobby = (load("res://ui/wireless_lobby.tscn") as PackedScene).instantiate() as WirelessLobby
	add_child(lobby)
	await await_process_frames(2)
	lobby.is_host = true
	lobby.call("_on_connected", pair[0], "guest")
	_guest_ms.set_ready(true)
	for _i: int in 10:
		pair[0].poll()
		pair[1].poll()
		await await_process_frames(1)
	var garage: GarageScreen = lobby.get_node("UiLayer").find_children("*", "GarageScreen", true, false)[0]
	garage.car_confirmed.emit(VehicleRegistry.BRUISER)
	await await_process_frames(2)
	var arena: ArenaSelectScreen = lobby.get_node("UiLayer").find_children("*", "ArenaSelectScreen", true, false)[0]
	arena.arena_confirmed.emit(ArenaRegistry.DESERT_CANYON, 0)
	await await_process_frames(2)
	assert_true(lobby.get("_net_battle") != null, "battle launched when Host finishes second")
	assert_false((lobby.get_node("UiLayer/LobbyPanel") as Control).visible, "lobby panel hidden in battle")
	assert_false((lobby.get_node("UiLayer/SetupBg") as Control).visible, "setup bg hidden in battle")
	lobby.queue_free()
	pair[0].close()
	pair[1].close()
	await await_process_frames(2)


func _build_worlds() -> void:
	_host_world = Node3D.new()
	_guest_world = Node3D.new()
	add_child(_host_world)
	add_child(_guest_world)
	ChassisFixture.build_ground(_host_world, 400.0)
	ChassisFixture.build_ground(_guest_world, 400.0)
	var h_cars: Array[ChassisPhysics] = [
		ChassisFixture.spawn_car(_host_world, Vector3(-4.0, 1.2, 0.0), 0.0, "prototype"),
		ChassisFixture.spawn_car(_host_world, Vector3(4.0, 1.2, 0.0), 0.0, "prototype")]
	var g_cars: Array[ChassisPhysics] = [
		ChassisFixture.spawn_car(_guest_world, Vector3(-4.0, 1.2, 0.0), 0.0, "prototype"),
		ChassisFixture.spawn_car(_guest_world, Vector3(4.0, 1.2, 0.0), 0.0, "prototype")]
	_host_auth = (load(AUTHORITY_SCRIPT) as Script).new()
	_guest_auth = (load(AUTHORITY_SCRIPT) as Script).new()
	add_child(_host_auth)
	add_child(_guest_auth)
	_host_rig_cars = h_cars
	_guest_rig_cars = g_cars
	var spawns: Array[Transform3D] = [
		Transform3D(Basis.IDENTITY, Vector3(-4.0, 1.2, 0.0)),
		Transform3D(Basis.IDENTITY, Vector3(4.0, 1.2, 0.0))]
	_host_rig = _rig(_host_world, h_cars, _host_auth)
	_guest_rig = _rig(_guest_world, g_cars, _guest_auth)
	_host_mc = _mc(_host_world, h_cars, _host_rig, spawns, _host_auth)
	_guest_mc = _mc(_guest_world, g_cars, _guest_rig, spawns, _guest_auth)
	_host_mc.round_ended.connect(func(w: int, hw: int, gw: int, ov: bool) -> void:
		_host_overs.append({"w": w, "hw": hw, "gw": gw, "over": ov}))
	_guest_mc.round_ended.connect(func(w: int, hw: int, gw: int, ov: bool) -> void:
		_guest_overs.append({"w": w, "hw": hw, "gw": gw, "over": ov}))


func _rig(world: Node3D, cars: Array[ChassisPhysics], auth: Node) -> CombatRig:
	var rig := CombatRig.new()
	world.add_child(rig)
	rig.setup(cars, [BoostMeter.new(Tuning.config), BoostMeter.new(Tuning.config)], [], 5, auth)
	return rig


func _mc(world: Node3D, cars: Array[ChassisPhysics], rig: CombatRig,
		spawns: Array[Transform3D], auth: Node) -> MatchController:
	var mc := MatchController.new()
	world.add_child(mc)
	mc.setup(cars, rig, [BoostMeter.new(Tuning.config), BoostMeter.new(Tuning.config)], spawns, null, null, auth)
	return mc
