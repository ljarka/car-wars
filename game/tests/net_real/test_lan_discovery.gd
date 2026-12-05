## T-023 real-socket LAN discovery + 1-tap lobby (wall clock, ADR 0006): unicast `127.0.0.1`
## beacons on ephemeral ports (loopback broadcast is unreliable on macOS), live add/remove with
## timeout, discovery → `HostFinder.join_target` → ENet join → `MatchSession` auto-start, and the
## double-Host-press guard on the new `WirelessLobby` screen.
extends TestCase


func test_unicast_discovery_and_expiry() -> void:
	var scanner: LanDiscovery = LanDiscovery.new()
	assert_true(scanner.start_scanning(0), "scanner bound an ephemeral port")
	assert_true(scanner.bound_port > 0, "ephemeral port exposed")
	var advertiser: LanDiscovery = LanDiscovery.new()
	assert_true(advertiser.start_advertising("MacHost", "cafe1234", 47778,
		"127.0.0.1", scanner.bound_port), "unicast advertising started")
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
	assert_eq(found.size(), 1, "beacon discovered once (deduped by instance id)")
	assert_eq(str(found[0]["id"]), "cafe1234", "instance id carried")
	assert_eq(str(found[0]["name"]), "MacHost", "host name carried")
	assert_eq(int(found[0]["port"]), 47778, "game port carried")
	assert_eq(str(found[0]["ip"]), "127.0.0.1", "unicast source ip")
	advertiser.stop()  # Host left: the row must expire (HOST_EXPIRE_MS 3500)
	deadline = Time.get_ticks_msec() + 5500
	while lost.is_empty() and Time.get_ticks_msec() < deadline:
		scanner.poll()
		await await_process_frames(1)
	assert_eq(lost.size(), 1, "silent host removed after the timeout")
	assert_eq(str(lost[0]), "cafe1234", "the expired instance id")
	scanner.stop()


func test_lan_lobby_one_tap_auto_start() -> void:
	var host_lan: LanMatchTransport = LanMatchTransport.new(3000, 8000)
	assert_eq(host_lan.host(0), OK, "host bound an ephemeral ENet port")
	var beacon: LanDiscovery = LanDiscovery.new()
	var scanner: LanDiscovery = LanDiscovery.new()
	assert_true(scanner.start_scanning(0), "scanner up")
	assert_true(beacon.start_advertising("Host", "beef01", host_lan.bound_port,
		"127.0.0.1", scanner.bound_port), "beacon up")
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
	var lan: LanMatchTransport = lobby.get("_lan") as LanMatchTransport
	assert_true(lan != null and lan.bound_port > 0, "first press hosts")
	assert_eq(lan.fsm.state, ConnectionFsm.State.ADVERTISING, "advertising")
	lobby.call("_start_host")
	assert_true(lobby.get("_lan") == lan, "second press is a no-op (no teardown/re-bind)")
	assert_eq(lan.bound_port, (lobby.get("_lan") as LanMatchTransport).bound_port, "port unchanged")
	lobby.call("_teardown_net")
	lobby.queue_free()
	await await_process_frames(2)