## Owner report 2026-12-05 (second crash): 2P Wireless → Hostuj → Wyjdź force-closes the app.
## Desktop repro: host on the real ENet port + UDP discovery, let it beacon/poll, then Leave
## (both the T-023 WirelessLobby and the T-013b NetSpike, since the phone APK may predate T-023).
extends TestCase

const LOBBY_SCENE: String = "res://ui/wireless_lobby.tscn"
const NET_SPIKE_SCENE: String = "res://ui/net_spike.tscn"


func test_lobby_host_then_leave() -> void:
	var lobby: WirelessLobby = (load(LOBBY_SCENE) as PackedScene).instantiate() as WirelessLobby
	add_child(lobby)
	await await_process_frames(2)
	lobby.call("_start_host")
	assert_true(lobby.get("_lan") != null, "host creates the LAN listener")
	await await_process_frames(40)  # discovery beacons + transport polls run
	lobby.call("_leave_lobby")
	await await_process_frames(5)
	assert_true(lobby.get("_lan") == null, "leave tears the LAN listener down")
	assert_true(lobby.get("_nearby") == null, "leave tears Nearby down")
	assert_true(lobby.get("transport") == null, "no transport left")
	lobby.queue_free()
	await await_process_frames(2)


func test_lobby_host_then_back_frees_scene() -> void:
	var lobby: WirelessLobby = (load(LOBBY_SCENE) as PackedScene).instantiate() as WirelessLobby
	add_child(lobby)
	await await_process_frames(2)
	lobby.call("_start_host")
	await await_process_frames(40)
	# Back button path: teardown + scene change frees the lobby while it was advertising.
	lobby.call("_teardown_net")
	lobby.queue_free()
	await await_process_frames(5)


## The v0.3.3 crash path: live transports torn down in the same stack as the scene swap.
## The Back handler must close them now and swap a frame later (SceneRouter queues the free).
func test_lobby_host_then_back_to_title() -> void:
	SceneRouter.set_host(self)
	var lobby: WirelessLobby = SceneRouter.goto_multiplayer() as WirelessLobby
	await await_process_frames(2)
	lobby.call("_start_host")
	await await_process_frames(40)
	(lobby.get("_join") as LobbyJoinPanel).back_requested.emit()
	assert_true(lobby.get("_lan") == null, "back tears the LAN listener down")
	await await_process_frames(10)
	assert_true(SceneRouter.current_screen is TitleScreen, "swapped to title")
	assert_true(not is_instance_valid(lobby), "old lobby freed at the safe end-of-frame flush")
	SceneRouter.clear_host()
	await await_process_frames(2)


func test_lobby_scan_then_back_to_title() -> void:
	SceneRouter.set_host(self)
	var lobby: WirelessLobby = SceneRouter.goto_multiplayer() as WirelessLobby
	await await_process_frames(2)
	lobby.call("_start_scan")
	await await_process_frames(40)
	(lobby.get("_join") as LobbyJoinPanel).back_requested.emit()
	assert_true(lobby.get("_nearby") == null, "back tears Nearby discovery down")
	await await_process_frames(10)
	assert_true(SceneRouter.current_screen is TitleScreen, "swapped to title")
	assert_true(not is_instance_valid(lobby), "old lobby freed at the safe end-of-frame flush")
	SceneRouter.clear_host()
	await await_process_frames(2)


func test_spike_host_then_leave() -> void:
	var spike: NetSpike = (load(NET_SPIKE_SCENE) as PackedScene).instantiate() as NetSpike
	add_child(spike)
	await await_process_frames(2)
	spike.call("_request_and_run", "host")
	assert_true(spike.get("_lan") != null, "host creates the LAN listener")
	await await_process_frames(40)
	spike.call("_disconnect_to_setup")
	await await_process_frames(5)
	assert_true(spike.get("_lan") == null, "leave tears the LAN listener down")
	spike.queue_free()
	await await_process_frames(2)
