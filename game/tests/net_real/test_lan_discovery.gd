## T-023 real-socket LAN discovery + 1-tap lobby (wall clock, ADR 0006): unicast `127.0.0.1`
## beacons on ephemeral ports (loopback broadcast is unreliable on macOS), live add/remove with
## timeout, discovery → `HostFinder.join_target` → ENet join → `MatchSession` auto-start, the
## double-Host-press guard on the new `WirelessLobby` screen, a failed LAN join (error + rescan +
## Nearby fallback instead of hanging on "Connecting") and a Host that cannot listen at all.
extends TestCase


func test_unicast_discovery_and_expiry() -> void:
	tick_budget = 2400  # wall clock: outlasts HOST_EXPIRE_MS
	var scanner: LanDiscovery = LanDiscovery.new()
	assert_true(scanner.start_scanning(0), "scanner bound an ephemeral port")
	assert_true(scanner.bound_port > 0, "ephemeral port exposed")
	scanner.probe_targets = PackedStringArray()  # loopback test: do not sweep host/CI subnets
	var advertiser: LanDiscovery = LanDiscovery.new()
	assert_true(advertiser.start_advertising("MacHost", "cafe1234", 47778,
		"127.0.0.1", scanner.bound_port, 0), "unicast advertising started")
	var found: Array[Dictionary] = []
	var lost: Array[String] = []
	scanner.host_found.connect(func(ip: String, hname: String, id: String, port: int) -> void:
		found.append({"ip": ip, "name": hname, "id": id, "port": port}))
	scanner.host_lost.connect(func(id: String) -> void: lost.append(id))
	var deadline: int = Time.get_ticks_msec() + 3000
	while found.is_empty() and Time.get_ticks_msec() < deadline:
		advertiser.poll()
		scanner.poll()
		await await_process_frames(1)
	if assert_eq(found.size(), 1, "beacon discovered once (deduped by instance id)"):
		assert_eq(str(found[0]["id"]), "cafe1234", "instance id carried")
		assert_eq(str(found[0]["name"]), "MacHost", "host name carried")
		assert_eq(int(found[0]["port"]), 47778, "game port carried")
		assert_eq(str(found[0]["ip"]), "127.0.0.1", "unicast source ip")
	advertiser.stop()  # Host left: the row must expire (HOST_EXPIRE_MS 3500)
	deadline = Time.get_ticks_msec() + 5500
	while lost.is_empty() and Time.get_ticks_msec() < deadline:
		scanner.poll()
		await await_process_frames(1)
	if lost.is_empty():
		scanner.poll()
	if assert_eq(lost.size(), 1, "silent host removed after the timeout"):
		assert_eq(str(lost[0]), "cafe1234", "the expired instance id")
	scanner.stop()


## iPhone path: the Host's broadcast never arrives; the Guest's unicast probe gets the beacon back.
func test_probe_finds_a_host_without_broadcast() -> void:
	tick_budget = 2400  # wall clock: outlasts HOST_EXPIRE_MS
	var host: LanDiscovery = LanDiscovery.new()
	assert_true(host.start_advertising("iPhone", "ab12cd34", 47778, "127.0.0.1", 9, 0), "beacons go nowhere")
	var scanner: LanDiscovery = LanDiscovery.new()
	assert_true(scanner.start_scanning(0), "scanner up")
	scanner.probe_targets = PackedStringArray(["127.0.0.1"])
	scanner.probe_port = host.bound_port
	var found: Array[String] = []
	var lost: Array[String] = []
	scanner.host_found.connect(func(ip: String, n: String, id: String, port: int) -> void:
		found.append("%s|%s|%s|%d" % [ip, n, id, port]))
	scanner.host_lost.connect(func(id: String) -> void: lost.append(id))
	var deadline: int = Time.get_ticks_msec() + 4500  # longer than HOST_EXPIRE_MS
	while Time.get_ticks_msec() < deadline:
		host.poll()
		scanner.poll()
		await await_process_frames(1)
	assert_eq(found, ["127.0.0.1|iPhone|ab12cd34|47778"] as Array[String], "found once through the probe")
	assert_true(lost.is_empty(), "repeated sweeps keep the row alive")
	host.stop()
	scanner.stop()


func test_sweep_targets() -> void:
	var t: PackedStringArray = LanDiscovery.sweep_targets(PackedStringArray(["192.168.0.7", "192.168.0.9"]))
	assert_eq(t.size(), 252, "one /24 without the own addresses")
	assert_true(t.has("192.168.0.1") and t.has("192.168.0.254"), "whole range")
	assert_false(t.has("192.168.0.7") or t.has("192.168.0.9"), "own addresses skipped")
	assert_true(LanDiscovery.sweep_targets(PackedStringArray()).is_empty(), "no Wi-Fi: nothing to probe")


func test_lan_lobby_one_tap_auto_start() -> void:
	var host_lan: LanMatchTransport = LanMatchTransport.new(3000, 8000)
	assert_eq(host_lan.host(0), OK, "host bound an ephemeral ENet port")
	var beacon: LanDiscovery = LanDiscovery.new()
	var scanner: LanDiscovery = LanDiscovery.new()
	assert_true(scanner.start_scanning(0), "scanner up")
	scanner.probe_targets = PackedStringArray()  # loopback test: do not sweep host/CI subnets
	assert_true(beacon.start_advertising("Host", "beef01", host_lan.bound_port,
		"127.0.0.1", scanner.bound_port, 0), "beacon up")
	var finder: HostFinder = HostFinder.new()
	scanner.host_found.connect(finder.add_lan)
	var deadline: int = Time.get_ticks_msec() + 3000
	while finder.list().is_empty() and Time.get_ticks_msec() < deadline:
		beacon.poll()
		scanner.poll()
		await await_process_frames(1)
	assert_eq(finder.list().size(), 1, "1-tap list has the discovered host")
	var target: Dictionary = HostFinder.join_target(finder.list()[0])
	assert_eq(str(target["kind"]), "lan", "LAN preferred")
	var guest_lan: LanMatchTransport = LanMatchTransport.new(3000, 8000)
	assert_eq(guest_lan.join(str(target["ip"]), int(target["port"])), OK, "joined by discovery")
	var host_ms: MatchSession = MatchSession.new()
	var guest_ms: MatchSession = MatchSession.new()
	add_child(host_ms)
	add_child(guest_ms)
	host_ms.auto_start = true
	guest_ms.auto_start = true
	host_ms.setup(host_lan, true, VehicleRegistry.CRUSHER, ArenaRegistry.SCRAPYARD_RING, "Host")
	guest_ms.setup(guest_lan, false, VehicleRegistry.VIPER, ArenaRegistry.DESERT_CANYON, "Guest")
	host_ms.set_ready(true)
	guest_ms.set_ready(true)
	deadline = Time.get_ticks_msec() + 6000
	while (host_ms.match_id == "" or guest_ms.match_id != host_ms.match_id) and Time.get_ticks_msec() < deadline:
		host_lan.poll()
		guest_lan.poll()
		await await_process_frames(1)
	assert_true(host_ms.match_id != "", "both READY auto-started over real LAN")
	assert_eq(guest_ms.match_id, host_ms.match_id, "Guest accepted match_start")
	assert_eq(guest_ms.arena_id, ArenaRegistry.SCRAPYARD_RING, "Guest adopted the Host arena")
	assert_eq(guest_ms.peer_car, VehicleRegistry.CRUSHER, "Guest learned the Host car")
	assert_eq(host_ms.peer_car, VehicleRegistry.VIPER, "Host learned the Guest car")
	beacon.stop()
	scanner.stop()
	host_ms.teardown()
	guest_ms.teardown()
	host_ms.queue_free()
	guest_ms.queue_free()
	host_lan.close()
	guest_lan.close()
	await await_process_frames(2)


func test_lobby_double_host_press_keeps_the_same_listener() -> void:
	var lobby: WirelessLobby = (load("res://ui/wireless_lobby.tscn") as PackedScene).instantiate() as WirelessLobby
	add_child(lobby)
	await await_process_frames(2)
	lobby.call("_start_host")
	var lan: LanMatchTransport = lobby.link.lan
	assert_true(lan != null and lan.bound_port > 0, "first press hosts")
	assert_eq(lan.fsm.state, ConnectionFsm.State.ADVERTISING, "advertising")
	lobby.call("_start_host")
	assert_true(lobby.link.lan == lan, "second press is a no-op (no teardown/re-bind)")
	assert_eq(lan.bound_port, (lobby.link.lan).bound_port, "port unchanged")
	lobby.call("_teardown_net")
	lobby.queue_free()
	await await_process_frames(2)

func test_lan_join_to_dead_port_fails_instead_of_hanging() -> void:
	var probe := LanMatchTransport.new()
	assert_eq(probe.host(0), OK, "probe grabs a free port")
	var dead_port: int = probe.bound_port
	probe.close()  # nobody listens there any more
	var guest := LanMatchTransport.new(100, 400)
	var failed: Array[String] = []
	var dropped: Array[String] = []
	guest.connection_failed.connect(func(r: String) -> void: failed.append(r))
	guest.peer_disconnected.connect(func(_id: String, r: String) -> void: dropped.append(r))
	assert_eq(guest.join("127.0.0.1", dead_port), OK, "connect attempt starts")
	var deadline: int = Time.get_ticks_msec() + 3000
	while failed.is_empty() and Time.get_ticks_msec() < deadline:
		guest.poll()
		await await_process_frames(1)
	assert_eq(failed.size(), 1, "join failure reported once")
	assert_true(dropped.is_empty(), "no peer_disconnected for a peer that never connected")
	assert_eq(guest.fsm.state, ConnectionFsm.State.ENDED, "FSM ENDED")
	guest.poll()
	assert_eq(failed.size(), 1, "no repeat after the transport is gone")
	guest.close()


func test_lobby_failed_lan_join_rescans_and_falls_back_to_nearby() -> void:
	var lobby: WirelessLobby = (load("res://ui/wireless_lobby.tscn") as PackedScene).instantiate() as WirelessLobby
	add_child(lobby)
	await await_process_frames(2)
	Tuning.set_value("net.end_timeout_ms", 3000)  # schema minimum: keeps the test short
	var probe := LanMatchTransport.new()
	probe.host(0)
	var dead_port: int = probe.bound_port
	probe.close()
	var entry: Dictionary = {"id": "dead0001", "name": "Ghost", "nearby_ep": "EP9",
		"lan_ip": "127.0.0.1", "lan_port": dead_port}
	lobby.call("_join_discovered", entry)
	var join: LobbyJoinPanel = lobby.get_node("UiLayer/JoinPanel") as LobbyJoinPanel
	var status: Label = join.get("_status") as Label
	var deadline: int = Time.get_ticks_msec() + 6000
	while status.text != tr("NET_ERR_CONNECT") % "127.0.0.1" and Time.get_ticks_msec() < deadline:
		await await_process_frames(1)
	assert_eq(status.text, tr("NET_ERR_CONNECT") % "127.0.0.1", "failure shown, not stuck on Connecting")
	assert_true(lobby.link.lan == null, "failed transport dropped")
	assert_true(join.visible, "back on the join page")
	assert_true(bool(join.get("_scanning")), "scan restarted so the host list refills")
	assert_true((lobby.get("_lan_failed") as Dictionary).has("dead0001"), "host remembered as LAN-failed")
	assert_eq(str(HostFinder.join_target(entry, true)["kind"]), "nearby", "next tap uses Nearby")
	Tuning.reset_all()
	Tuning.save_now()
	lobby.call("_teardown_net")
	lobby.queue_free()
	await await_process_frames(2)


func test_lobby_host_fails_loudly_when_nothing_can_listen() -> void:
	var lobby: WirelessLobby = (load("res://ui/wireless_lobby.tscn") as PackedScene).instantiate() as WirelessLobby
	add_child(lobby)
	await await_process_frames(2)
	lobby.host_port = 70000  # unbindable (a busy port can't be forced: ENet reuses UDP addresses)
	TestLog.expect_errors_begin()
	lobby.call("_start_host")  # desktop: no Nearby either
	TestLog.expect_errors_end(1)
	var join: LobbyJoinPanel = lobby.get_node("UiLayer/JoinPanel") as LobbyJoinPanel
	assert_eq((join.get("_status") as Label).text, tr("LOBBY_HOST_FAILED"), "host failure shown")
	assert_true(join.visible, "stays on the join page")
	assert_false((lobby.get_node("UiLayer/LobbyPanel") as Control).visible, "no endless waiting lobby")
	assert_false(lobby.is_host, "role cleared")
	assert_true(lobby.link.lan == null, "failed listener dropped")
	lobby.queue_free()
	await await_process_frames(2)
