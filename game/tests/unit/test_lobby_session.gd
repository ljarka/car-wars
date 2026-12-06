## T-023 Shared Lobby session logic: car pick + READY sync over `lobby_state`, Host arena
## adoption, `auto_start` on both READY, the Nearby bandwidth gate (already-HIGH /
## upgrade-in-time / timeout paths on a fake Nearby transport, specs/networking.md §2),
## auto-rematch, LAN-preferred `HostFinder.join_target`, and the localized reject mapping.
extends TestCase

var _pair: Array[MatchTransport] = []
var _host_ms: MatchSession = null
var _guest_ms: MatchSession = null


func after_each() -> void:
	for ms: MatchSession in [_host_ms, _guest_ms]:
		if ms != null and is_instance_valid(ms):
			ms.teardown()
			ms.queue_free()
	_host_ms = null
	_guest_ms = null
	for t: MatchTransport in _pair:
		t.close()
	_pair = []
	Tuning.reset_all()
	Tuning.save_now()
	Authority.reset()
	Engine.time_scale = 1.0


func _setup_loopback() -> void:
	_pair = LoopbackMatchTransport.create_pair(7)
	_pair[0].configure(20, 5, 0.0)
	_pair[1].configure(20, 5, 0.0)
	_pair[0].connect_pair()
	_host_ms = MatchSession.new()
	_guest_ms = MatchSession.new()
	add_child(_host_ms)
	add_child(_guest_ms)
	_host_ms.auto_start = true
	_guest_ms.auto_start = true
	_host_ms.setup(_pair[0], true, VehicleRegistry.CRUSHER, ArenaRegistry.SCRAPYARD_RING, "Host")
	_guest_ms.setup(_pair[1], false, VehicleRegistry.VIPER, ArenaRegistry.DESERT_CANYON, "Guest")


func _pump(frames: int) -> void:
	for _i: int in frames:
		if _pair.size() == 2:
			_pair[0].poll()
			_pair[1].poll()
		await await_process_frames(1)


func test_car_ready_sync_and_auto_start() -> void:
	_setup_loopback()
	await _pump(30)
	assert_true(_host_ms.lobby_complete and _guest_ms.lobby_complete, "handshake done")
	assert_eq(_guest_ms.peer_car, VehicleRegistry.CRUSHER, "Guest learned the Host car")
	assert_eq(_host_ms.peer_car, VehicleRegistry.VIPER, "Host learned the Guest car")
	assert_eq(_guest_ms.arena_id, ArenaRegistry.SCRAPYARD_RING, "Guest adopted the Host arena")
	# Mirror match: both pick the same car independently.
	_host_ms.set_car(VehicleRegistry.INTERCEPTOR)
	_guest_ms.set_car(VehicleRegistry.INTERCEPTOR)
	await _pump(20)
	assert_eq(_host_ms.peer_car, VehicleRegistry.INTERCEPTOR, "Host sees the Guest's new car")
	assert_eq(_guest_ms.peer_car, VehicleRegistry.INTERCEPTOR, "Guest sees the Host's new car")
	_host_ms.set_arena(ArenaRegistry.ROOFTOP_HELIPAD)
	await _pump(20)
	assert_eq(_guest_ms.arena_id, ArenaRegistry.ROOFTOP_HELIPAD, "arena change replicated")
	# One READY is not enough.
	_guest_ms.set_ready(true)
	await _pump(20)
	assert_true(_host_ms.guest_ready, "Host sees the Guest READY")
	assert_eq(_host_ms.match_id, "", "no start before both READY")
	_host_ms.set_ready(true)
	await _pump(30)
	assert_true(_host_ms.match_id != "", "both READY auto-started the match (LAN: no gate)")
	assert_eq(_guest_ms.match_id, _host_ms.match_id, "Guest accepted match_start")
	assert_true(Tuning.config.in_session(), "session tuning locked")


func test_auto_rematch_after_both_votes() -> void:
	_setup_loopback()
	await _pump(30)
	_host_ms.set_ready(true)
	_guest_ms.set_ready(true)
	await _pump(30)
	var first_id: String = _host_ms.match_id
	assert_true(first_id != "", "first match started")
	_host_ms.vote_rematch()
	_guest_ms.vote_rematch()
	await _pump(30)
	assert_true(_host_ms.match_id != "" and _host_ms.match_id != first_id, "fresh auto rematch")
	assert_eq(_guest_ms.match_id, _host_ms.match_id, "Guest accepted the rematch")


## Synchronous fake Nearby pair (tests/support/fake_nearby_transport.gd): `transport_name() ==
## "nearby"` arms the bandwidth gate; `bandwidth_quality` / `bandwidth_changed` are duck-typed by
## `MatchSession`. Used through base-typed vars + `set`/`emit_signal` (script-leak gotcha).
const FAKE_NEARBY_SCRIPT: String = "res://tests/support/fake_nearby_transport.gd"


func _setup_fake_nearby(host_quality: int) -> Array[MatchTransport]:
	var fh: MatchTransport = (load(FAKE_NEARBY_SCRIPT) as Script).new()
	var fg: MatchTransport = (load(FAKE_NEARBY_SCRIPT) as Script).new()
	fh.set("peer_ref", weakref(fg))
	fg.set("peer_ref", weakref(fh))
	fh.set("bandwidth_quality", host_quality)
	_guest_ms = MatchSession.new()
	_host_ms = MatchSession.new()
	add_child(_guest_ms)
	add_child(_host_ms)
	_guest_ms.auto_start = true
	_host_ms.auto_start = true
	_guest_ms.setup(fg, false, VehicleRegistry.VIPER, ArenaRegistry.DESERT_CANYON, "Guest")
	_host_ms.setup(fh, true, VehicleRegistry.CRUSHER, ArenaRegistry.SCRAPYARD_RING, "Host")
	# Synchronous delivery drops sends made before the peer's session exists — re-send the
	# handshake on `peer_connected`, exactly like the real async transports do.
	fh.peer_connected.emit("guest")
	fg.peer_connected.emit("host")
	return [fh, fg]


func test_gate_already_high_starts_immediately() -> void:
	var t0: float = RealClock.now_ms()
	var fakes: Array[MatchTransport] = _setup_fake_nearby(3)  # HIGH already reported
	_host_ms.set_ready(true)
	_guest_ms.set_ready(true)
	assert_false(_host_ms.optimizing, "no optimizing when the link is already HIGH")
	assert_true(_host_ms.match_id != "", "both READY started at once")
	assert_eq(_guest_ms.match_id, _host_ms.match_id, "Guest accepted match_start")
	for t: MatchTransport in fakes:
		t.close()
	RealClock.set_virtual(RealClock.is_virtual(), t0)


func test_gate_upgrade_in_time_starts_on_high() -> void:
	var t0: float = RealClock.now_ms()
	var fakes: Array[MatchTransport] = _setup_fake_nearby(2)  # MEDIUM (Bluetooth)
	_host_ms.set_ready(true)
	_guest_ms.set_ready(true)
	assert_true(_host_ms.optimizing, "both READY below HIGH shows Optimizing")
	assert_eq(_host_ms.match_id, "", "match waits for the Wi-Fi upgrade")
	assert_true(_guest_ms.peer_optimizing, "Guest mirrors the optimizing state")
	RealClock.advance_virtual(5000.0)  # upgrade arrives inside the 10 s window
	fakes[0].emit_signal("bandwidth_changed", 3)
	assert_false(_host_ms.optimizing, "optimizing cleared on HIGH")
	assert_true(_host_ms.match_id != "", "upgrade started the match")
	assert_eq(_guest_ms.match_id, _host_ms.match_id, "Guest accepted match_start")
	for t: MatchTransport in fakes:
		t.close()
	RealClock.set_virtual(RealClock.is_virtual(), t0)


func test_gate_timeout_starts_without_upgrade() -> void:
	var t0: float = RealClock.now_ms()
	var fakes: Array[MatchTransport] = _setup_fake_nearby(2)
	_host_ms.set_ready(true)
	_guest_ms.set_ready(true)
	assert_true(_host_ms.optimizing, "waiting for the upgrade")
	RealClock.advance_virtual(Tuning.get_float("net.nearby_upgrade_wait_s") * 1000.0 + 1000.0)
	await await_process_frames(2)  # MatchSession._process sees the expired deadline
	assert_true(_host_ms.match_id != "", "timeout started the match anyway")
	assert_eq(_guest_ms.match_id, _host_ms.match_id, "Guest accepted match_start")
	var gate: LobbyGate = _host_ms.get("_gate") as LobbyGate
	assert_true(gate.timed_out, "timeout flagged (started_without_wifi_upgrade)")
	for t: MatchTransport in fakes:
		t.close()
	RealClock.set_virtual(RealClock.is_virtual(), t0)


func test_join_target_prefers_lan() -> void:
	var entry: Dictionary = {"id": "ab12", "name": "H", "nearby_ep": "EP1",
		"lan_ip": "192.168.1.5", "lan_port": 47778}
	var target: Dictionary = HostFinder.join_target(entry)
	assert_eq(str(target["kind"]), "lan", "LAN preferred when both badges exist")
	assert_eq(str(target["ip"]), "192.168.1.5", "LAN ip carried")
	entry["lan_ip"] = ""
	target = HostFinder.join_target(entry)
	assert_eq(str(target["kind"]), "nearby", "Nearby fallback")
	assert_eq(str(target["ep"]), "EP1", "Nearby endpoint carried")
	entry["lan_ip"] = "192.168.1.5"
	assert_eq(str(HostFinder.join_target(entry, true)["kind"]), "nearby", "LAN-failed host goes Nearby")
	entry["nearby_ep"] = ""
	assert_eq(str(HostFinder.join_target(entry, true)["kind"]), "lan", "no Nearby badge: LAN retried")
	entry["lan_ip"] = ""
	assert_true(HostFinder.join_target(entry).is_empty(), "nothing to join")


func test_2p_title_opens_lobby_first() -> void:
	# Owner 2026-12-06: connect first, pick afterwards.
	SceneRouter.set_host(self)
	var title: TitleScreen = SceneRouter.goto_title()
	await await_process_frames(2)
	title.multiplayer_pressed.emit()
	await await_process_frames(2)
	assert_true(SceneRouter.current_screen is WirelessLobby, "2P goes straight to the lobby")
	SceneRouter.clear_host()
	await await_process_frames(2)


func test_connect_then_host_picks_car_and_arena() -> void:
	_pair = LoopbackMatchTransport.create_pair(7)
	_pair[0].configure(20, 5, 0.0)
	_pair[1].configure(20, 5, 0.0)
	_pair[0].connect_pair()
	_guest_ms = MatchSession.new()
	add_child(_guest_ms)
	_guest_ms.setup(_pair[1], false, VehicleRegistry.VIPER, ArenaRegistry.DESERT_CANYON, "Guest")
	var lobby: WirelessLobby = (load("res://ui/wireless_lobby.tscn") as PackedScene).instantiate() as WirelessLobby
	add_child(lobby)
	await await_process_frames(2)
	lobby.is_host = true
	lobby.call("_on_connected", _pair[0], "guest")
	await _pump(4)
	var garage: GarageScreen = lobby.get_node("UiLayer").find_children("*", "GarageScreen", true, false)[0]
	assert_true(garage != null and lobby.pick.is_open(), "connected -> Garage overlay (link kept)")
	assert_false((lobby.get_node("UiLayer/LobbyPanel") as Control).visible, "no lobby panel while picking")
	garage.car_confirmed.emit(VehicleRegistry.BRUISER)
	await await_process_frames(2)
	var arenas: Array[Node] = lobby.get_node("UiLayer").find_children("*", "ArenaSelectScreen", true, false)
	assert_eq(arenas.size(), 1, "Host goes on to Arena Select")
	(arenas[0] as ArenaSelectScreen).arena_confirmed.emit(ArenaRegistry.PRAIRIE_FARM, 0)
	await _pump(6)
	var ms: MatchSession = lobby.get("_ms") as MatchSession
	assert_true(ms.host_ready, "confirming the arena = READY")
	assert_eq(_guest_ms.peer_car, VehicleRegistry.BRUISER, "Guest sees the Host's car")
	assert_eq(_guest_ms.arena_id, ArenaRegistry.PRAIRIE_FARM, "Guest gets the Host's arena")
	assert_true((lobby.get_node("UiLayer/LobbyPanel") as Control).visible, "waiting panel after picking")
	assert_true((lobby.get_node("UiLayer/LobbyPanel/Box/CarsRow") as Control).visible and (lobby.get_node("UiLayer/LobbyPanel/Box/ArenaBtn") as Control).visible, "cars & arena shown after picking")
	assert_false(lobby.pick.is_open(), "pick overlays closed")
	lobby.queue_free()
	await await_process_frames(2)


func test_guest_picks_car_only() -> void:
	var lobby: WirelessLobby = (load("res://ui/wireless_lobby.tscn") as PackedScene).instantiate() as WirelessLobby
	add_child(lobby)
	await await_process_frames(2)
	lobby.pick.layer = lobby.get_node("UiLayer")
	var garage: GarageScreen = lobby.pick.open_garage(VehicleRegistry.CRUSHER, false, ArenaRegistry.DESERT_CANYON)
	await await_process_frames(2)
	garage.car_confirmed.emit(VehicleRegistry.INTERCEPTOR)
	await await_process_frames(2)
	assert_eq(lobby.get_node("UiLayer").find_children("*", "ArenaSelectScreen", true, false).size(), 0,
		"Guest never sees Arena Select")
	assert_false(lobby.pick.is_open(), "Guest pick done after the Garage")
	assert_eq(lobby.pick.car, VehicleRegistry.INTERCEPTOR, "Guest car kept")
	lobby.queue_free()
	await await_process_frames(2)


func test_lobby_reject_is_localized() -> void:
	var lobby: WirelessLobby = (load("res://ui/wireless_lobby.tscn") as PackedScene).instantiate() as WirelessLobby
	add_child(lobby)
	await await_process_frames(2)
	lobby.call("_on_rejected", "incompatible_protocol")
	var join: LobbyJoinPanel = lobby.get_node("UiLayer/JoinPanel") as LobbyJoinPanel
	var status: Label = join.get("_status") as Label
	assert_eq(status.text, tr("LOBBY_REJECT_UPDATE"),
		"protocol mismatch shows the localized update message")
	lobby.call("_on_rejected", "incompatible_session_tuning")
	assert_eq(status.text, tr("LOBBY_REJECT_SESSION"), "session tuning mismatch localized")
	lobby.queue_free()
	await await_process_frames(2)

func test_unready_clears_optimizing() -> void:
	var t0: float = RealClock.now_ms()
	var fakes: Array[MatchTransport] = _setup_fake_nearby(2)
	_host_ms.set_ready(true)
	_guest_ms.set_ready(true)
	assert_true(_host_ms.optimizing, "waiting for the upgrade")
	_guest_ms.set_ready(false)
	assert_false(_host_ms.optimizing, "Guest un-READY cancels Optimizing on the Host")
	_host_ms.set_ready(false)
	assert_false(_guest_ms.peer_optimizing, "Guest no longer shows Optimizing")
	assert_eq(_host_ms.match_id, "", "no match started")
	for t: MatchTransport in fakes:
		t.close()
	RealClock.set_virtual(RealClock.is_virtual(), t0)


func test_lobby_pickers_reset_between_sessions() -> void:
	var lobby: WirelessLobby = (load("res://ui/wireless_lobby.tscn") as PackedScene).instantiate() as WirelessLobby
	add_child(lobby)
	await await_process_frames(2)
	var p1: LobbyCarPicker = lobby.get_node("UiLayer/LobbyPanel/Box/CarsRow/P1Picker") as LobbyCarPicker
	var p2: LobbyCarPicker = lobby.get_node("UiLayer/LobbyPanel/Box/CarsRow/P2Picker") as LobbyCarPicker
	var own: String = lobby.get("_local_car") as String
	var other: String = VehicleRegistry.VIPER if own != VehicleRegistry.VIPER else VehicleRegistry.BRUISER
	p1.set_car(other)  # leftovers of a previous session as Guest (P1 = that Host's car)
	p2.set_car(own)
	lobby.is_host = true
	lobby.call("_refresh_lobby")
	assert_false((lobby.get_node("UiLayer/LobbyPanel/Box/CarsRow") as Control).visible or (lobby.get_node("UiLayer/LobbyPanel/Box/ArenaBtn") as Control).visible, "no cars or arena before peer joins")
	assert_eq(p1.car_id, own, "new Host sees its own car in P1")
	assert_eq(p2.car_id, "", "P2 empty while waiting for a Guest")
	lobby.is_host = false
	lobby.call("_refresh_lobby")
	assert_eq(p2.car_id, own, "Guest sees its own car in P2")
	assert_eq(p1.car_id, "", "P1 empty until the Host's lobby_state")
	lobby.queue_free()
	await await_process_frames(2)
