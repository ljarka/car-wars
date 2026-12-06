## T-022: 2P match handshake, session tuning and launch coordination over any `MatchTransport`
## (specs/networking.md §4.1, §4.3, ADR 0009/0012/0015). Both peers exchange `hello` (protocol +
## tuning hashes) and `lobby_state` (cars + the Host's arena); the Host then sends `match_start`
## (fresh non-zero `match_id`, seed, `sim`-only `tuning_diff`, effective `sim_config_hash`).
## BOTH sides apply the diff via `Tuning.begin_session` (Host: its own diff — identical values,
## `sim` becomes read-only; Guest: defaults + Host diff in memory, own overrides file untouched)
## and verify the hash, then emit `match_starting` so the UI launches the same BattleScene.
## `reject` on any hash mismatch, `rematch_vote` for a fresh match, `leave_lobby` / disconnect
## restores each side's own `sim` overrides (`Tuning.end_session`).
## Public: `setup(transport, is_host, local_car, arena_id, player_name)`, `set_arena(id)` (Host,
## pre-start), `set_car(id)` / `set_ready(on)` (both peers, T-023 lobby), `start_match() -> Dictionary`
## (Host), `vote_rematch()`, `teardown()`; vars `is_host`, `local_car`, `peer_car`, `arena_id`,
## `match_id`, `lobby_complete`, `host_ready`, `guest_ready`, `auto_start`, `optimizing`,
## `peer_optimizing`; signals `lobby_ready(peer_car, arena_id)`, `lobby_changed()`,
## `match_starting(match_start)`, `rejected(reason)`, `peer_left()`, `rematch_ready()`.
## `auto_start` (T-023 lobby): both READY + the Nearby bandwidth gate open (`LobbyGate`, §2) →
## the Host sends `match_start` automatically; `optimizing` replicates to the Guest in `lobby_state`.
class_name MatchSession
extends Node

signal lobby_ready(peer_car: String, arena_id: String)
signal lobby_changed()
signal match_starting(match_start: Dictionary)
signal rejected(reason: String)
signal peer_left()
signal rematch_ready()

var is_host: bool = false
var local_car: String = ""
var peer_car: String = ""
var arena_id: String = ArenaRegistry.DESERT_CANYON
var match_id: String = ""
var lobby_complete: bool = false
var host_ready: bool = false
var guest_ready: bool = false
var auto_start: bool = false
var optimizing: bool = false
var peer_optimizing: bool = false

var _transport: MatchTransport = null
var _player_name: String = "Player"
var _peer_hello_ok: bool = false
var _started: bool = false
var _local_voted: bool = false
var _peer_voted: bool = false
var _gate: LobbyGate = LobbyGate.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func setup(transport: MatchTransport, p_is_host: bool, p_local_car: String,
		p_arena_id: String, p_player_name: String = "Player") -> void:
	_transport = transport
	is_host = p_is_host
	local_car = p_local_car
	arena_id = p_arena_id
	_player_name = p_player_name
	transport.packet_received.connect(_on_packet)
	transport.peer_disconnected.connect(_on_peer_disconnected)
	transport.peer_connected.connect(_on_peer_connected)
	_arm_gate()
	_send_hello()
	_send_lobby_state()


## Real transports (LAN/Nearby) connect asynchronously: (re)send the handshake once the peer is
## actually connected, since sends before that are dropped. Loopback is already connected here.
func _on_peer_connected(_peer_id: String) -> void:
	_arm_gate()
	_send_hello()
	_send_lobby_state()


## Nearby only (§2): the upgrade timer starts at `peer_connected`; duck-typed so the base
## `MatchTransport` interface stays free of Nearby specifics (LAN/loopback = gate inactive).
func _arm_gate() -> void:
	if _transport == null or _transport.transport_name() != "nearby":
		return
	_gate.arm(RealClock.now_ms(), Tuning.get_float("net.nearby_upgrade_wait_s"))
	var q: Variant = _transport.get("bandwidth_quality")
	if q != null:
		_gate.set_quality(int(q))
	if _transport.has_signal("bandwidth_changed") and not _transport.is_connected("bandwidth_changed", _on_bandwidth):
		_transport.connect("bandwidth_changed", _on_bandwidth)


func _on_bandwidth(quality: int) -> void:
	_gate.set_quality(quality)
	if optimizing and _gate.is_open(RealClock.now_ms()):
		optimizing = false
		_send_lobby_state()
		_maybe_start()


## T-023 lobby: either peer may pick any roster car before the match (mirror matches allowed).
func set_car(p_car_id: String) -> void:
	if _started or p_car_id == "" or p_car_id == local_car:
		return
	local_car = p_car_id
	_send_lobby_state()
	lobby_changed.emit()


## T-023 lobby: READY toggle; with `auto_start` the Host launches once both are READY and the
## bandwidth gate is open.
func set_ready(on: bool) -> void:
	if _started:
		return
	if is_host:
		host_ready = on
	else:
		guest_ready = on
	_send_lobby_state()
	lobby_changed.emit()
	_maybe_start()


func _process(_delta: float) -> void:
	if auto_start and is_host and optimizing and _gate.is_open(RealClock.now_ms()):
		optimizing = false
		_send_lobby_state()
		_maybe_start()


func _maybe_start() -> void:
	if not auto_start or not is_host or _started or not lobby_complete:
		return
	if not host_ready or not guest_ready:
		if optimizing:  # either side un-READY cancels "Optimizing connection…" (gate keeps its deadline)
			optimizing = false
			_send_lobby_state()
			lobby_changed.emit()
		return
	if _gate.is_open(RealClock.now_ms()):
		start_match()
	elif not optimizing:
		optimizing = true
		_send_lobby_state()
		lobby_changed.emit()


## Host only, before the match starts: pick the arena both phones will play on.
func set_arena(p_arena_id: String) -> void:
	if not is_host or _started:
		return
	arena_id = p_arena_id
	_send_lobby_state()
	lobby_changed.emit()


## Host only: generate a fresh match, send `match_start`, lock `sim` tuning on both sides.
func start_match() -> Dictionary:
	if not is_host or not lobby_complete:
		return {}
	if _started and not (_local_voted and _peer_voted):
		return {}
	_started = true
	_local_voted = false
	_peer_voted = false
	optimizing = false
	if _gate.active and _gate.quality < LobbyGate.QUALITY_HIGH and FlightLog != null:
		FlightLog.note(FlightRecorder.Category.NET, "started_without_wifi_upgrade quality=%d" % _gate.quality)
	match_id = NetCodecReliable.random_match_id()
	var diff: Dictionary = Tuning.config.host_sim_diff()
	var msg: Dictionary = {"match_id": match_id, "arena": arena_id, "host_car": local_car,
		"guest_car": peer_car, "seed": randi(), "tuning_diff": diff,
		"sim_config_hash": Tuning.config.sim_config_hash()}
	_transport.send_reliable(NetCodecReliable.encode_match_start(match_id, arena_id, local_car,
		peer_car, int(msg["seed"]), diff, str(msg["sim_config_hash"])))
	Tuning.begin_session(diff)  # Host: identical values, `sim` read-only for the session
	match_starting.emit(msg)
	return msg


func vote_rematch() -> void:
	_local_voted = true
	if _transport != null:
		_transport.send_reliable(NetCodecReliable.encode_message(NetCodecReliable.TYPE_REMATCH_VOTE))
	_check_rematch()


func teardown() -> void:
	if Tuning.config.in_session():
		Tuning.end_session()
	if _transport != null:
		if _transport.packet_received.is_connected(_on_packet):
			_transport.packet_received.disconnect(_on_packet)
		if _transport.peer_disconnected.is_connected(_on_peer_disconnected):
			_transport.peer_disconnected.disconnect(_on_peer_disconnected)
		if _transport.peer_connected.is_connected(_on_peer_connected):
			_transport.peer_connected.disconnect(_on_peer_connected)
		if _transport.has_signal("bandwidth_changed") and _transport.is_connected("bandwidth_changed", _on_bandwidth):
			_transport.disconnect("bandwidth_changed", _on_bandwidth)
	_transport = null
	_gate.active = false


func _send_hello() -> void:
	var app: String = str(ProjectSettings.get_setting("application/config/version", "0.0.0"))
	if app == "":
		app = "0.0.0"
	_transport.send_reliable(NetCodecReliable.encode_hello(app, _player_name,
		Tuning.config.sim_schema_hash(), Tuning.config.sim_defaults_hash()))


func _send_lobby_state() -> void:
	var hc: String = local_car if is_host else peer_car
	var gc: String = peer_car if is_host else local_car
	_transport.send_reliable(NetCodecReliable.encode_lobby_state(hc, gc, arena_id,
		host_ready, guest_ready, optimizing))


func _on_packet(bytes: PackedByteArray, reliable: bool) -> void:
	if not reliable or NetCodec.packet_type(bytes) != NetCodec.PacketType.RELIABLE_JSON:
		return
	var msg: Dictionary = NetCodecReliable.decode_message(bytes)
	if msg.is_empty():
		return
	match str(msg["type"]):
		NetCodecReliable.TYPE_HELLO:
			_on_hello(msg)
		NetCodecReliable.TYPE_LOBBY_STATE:
			_on_lobby_state(msg)
		NetCodecReliable.TYPE_MATCH_START:
			_on_match_start(msg)
		NetCodecReliable.TYPE_REJECT:
			rejected.emit(str(msg["reason"]))
		NetCodecReliable.TYPE_REMATCH_VOTE:
			_peer_voted = true
			_check_rematch()
		NetCodecReliable.TYPE_LEAVE_LOBBY:
			peer_left.emit()


func _on_hello(msg: Dictionary) -> void:
	var reason: String = ""
	if int(msg["protocol_version"]) != NetCodecReliable.PROTOCOL_VERSION:
		reason = "incompatible_protocol"
	elif str(msg["sim_schema_hash"]) != Tuning.config.sim_schema_hash():
		reason = "incompatible_tuning_schema"
	elif str(msg["sim_defaults_hash"]) != Tuning.config.sim_defaults_hash():
		reason = "incompatible_tuning_defaults"
	if reason != "":
		_transport.send_reliable(NetCodecReliable.encode_reject(reason))
		rejected.emit(reason)
		return
	_peer_hello_ok = true
	_check_lobby()


func _on_lobby_state(msg: Dictionary) -> void:
	peer_car = str(msg["guest_car"]) if is_host else str(msg["host_car"])
	if is_host:
		guest_ready = bool(msg["guest_ready"])
	else:
		host_ready = bool(msg["host_ready"])
		arena_id = str(msg["arena"]) if str(msg["arena"]) != "" else arena_id
		peer_optimizing = bool(msg.get("optimizing", false))
	lobby_changed.emit()
	_check_lobby()
	_maybe_start()


func _on_match_start(msg: Dictionary) -> void:
	if is_host or _started:
		return
	var problems: PackedStringArray = Tuning.begin_session(msg["tuning_diff"] as Dictionary)
	if not problems.is_empty() or Tuning.config.sim_config_hash() != str(msg["sim_config_hash"]):
		Tuning.end_session()
		_transport.send_reliable(NetCodecReliable.encode_reject("incompatible_session_tuning"))
		rejected.emit("incompatible_session_tuning")
		return
	_started = true
	match_id = str(msg["match_id"])
	arena_id = str(msg["arena"])
	match_starting.emit(msg)


func _check_lobby() -> void:
	if lobby_complete or not _peer_hello_ok or peer_car == "":
		return
	lobby_complete = true
	_send_lobby_state()
	lobby_ready.emit(peer_car, arena_id)
	_maybe_start()


func _check_rematch() -> void:
	if _local_voted and _peer_voted:
		_started = false  # both sides may accept / send a fresh match_start
		_local_voted = false
		_peer_voted = false
		rematch_ready.emit()
		_maybe_start()  # auto_start lobby: both votes = both READY, launch the fresh match


func _on_peer_disconnected(_id: String, _reason: String) -> void:
	peer_left.emit()
