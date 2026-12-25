## T-023 Shared Lobby capture fixture (ADR 0007): drives `WirelessLobby` into one of its states
## for `./scripts/capture-scene.sh res://tests/capture/lobby_<state>_capture.tscn out.png`.
## States: setup / host_waiting / join_list / picking / optimizing / error / coop_arena / coop_lobby (T-059). The loopback and fake
## Nearby peers live only in this fixture (no second window needed).
extends Node

const FAKE_NEARBY_SCRIPT: String = "res://tests/support/fake_nearby_transport.gd"

@export var state: String = "setup"

var _lobby: WirelessLobby = null
var _peer_ms: MatchSession = null
var _pair: Array[MatchTransport] = []


func _ready() -> void:
	_lobby = (load("res://ui/wireless_lobby.tscn") as PackedScene).instantiate() as WirelessLobby
	add_child(_lobby)
	await get_tree().process_frame
	if not is_instance_valid(_lobby):
		return  # load-checker frees instantly; only real captures advance frames
	match state:
		"host_waiting":
			_lobby.call("_start_host")
		"join_list":
			_lobby.call("_start_scan")
			var finder: HostFinder = _lobby.link.finder
			finder.add_lan("192.168.1.42", "Lukasz", "aa11", 47778)
			finder.add_nearby("EP1", "Lukasz", "aa11")
			finder.add_lan("192.168.1.77", "Ania", "bb22", 47778)
		"picking":
			_setup_loopback_peer()
		"coop_arena", "coop_lobby":
			_setup_loopback_peer()
			await _pick_coop()
		"optimizing":
			_setup_fake_nearby_peer()
		"error":
			_lobby.call("_on_rejected", "incompatible_protocol")


## Host: Garage confirmed, co-op picked on Arena Select; `coop_lobby` also confirms the arena.
func _pick_coop() -> void:
	while not _lobby.pick.is_open():
		await get_tree().process_frame
	_lobby.pick.mode.coop = true
	_lobby.pick._on_car_confirmed(VehicleRegistry.CRUSHER)
	if state == "coop_lobby":
		var arenas: ArenaSelectScreen = _lobby.pick._screen as ArenaSelectScreen
		arenas.arena_confirmed.emit(ArenaRegistry.PRAIRIE_FARM, BotBrain.Difficulty.NORMAL)


func _process(_delta: float) -> void:
	for t: MatchTransport in _pair:
		t.poll()


func _exit_tree() -> void:
	for t: MatchTransport in _pair:
		t.close()
	_pair = []


func _setup_loopback_peer() -> void:
	_pair = LoopbackMatchTransport.create_pair(3)
	_pair[0].configure(0, 0, 0.0)
	_pair[1].configure(0, 0, 0.0)
	_pair[0].connect_pair()
	_peer_ms = MatchSession.new()
	add_child(_peer_ms)
	_peer_ms.setup(_pair[1], false, VehicleRegistry.VIPER, ArenaRegistry.DESERT_CANYON, "Ania")
	_lobby.is_host = true
	_lobby.link.adopt(_pair[0], "ania")


func _setup_fake_nearby_peer() -> void:
	var fh: MatchTransport = (load(FAKE_NEARBY_SCRIPT) as Script).new()
	var fg: MatchTransport = (load(FAKE_NEARBY_SCRIPT) as Script).new()
	fh.set("peer_ref", weakref(fg))
	fg.set("peer_ref", weakref(fh))
	fh.set("bandwidth_quality", 2)  # MEDIUM: the gate waits for the Wi-Fi upgrade
	_pair = [fh, fg]
	_peer_ms = MatchSession.new()
	add_child(_peer_ms)
	_peer_ms.setup(fg, false, VehicleRegistry.BRUISER, ArenaRegistry.DESERT_CANYON, "Ania")
	_lobby.is_host = true
	_lobby.link.adopt(fh, "ania")
	fh.peer_connected.emit("guest")
	fg.peer_connected.emit("host")
	var ms: MatchSession = _lobby.get("_ms") as MatchSession
	ms.set_ready(true)
	_peer_ms.set_ready(true)