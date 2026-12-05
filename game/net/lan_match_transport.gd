## ENet/UDP LAN implementation of `MatchTransport` (ADR 0004, specs/networking.md §1, T-008c).
## Supports Host (`host(port)`) and Join-by-IP (`join(ip, port)`) over 3 ENet channels:
## channel 0 = reliable ordered, channel 1 = unreliable ordered (fast gameplay),
## channel 2 = unreliable unsequenced (low-priority media, e.g. Face-Cam T-026b).
## Drives `ConnectionFsm` (`PERMISSION_GATE` passes through). Poll from a `PROCESS_MODE_ALWAYS` node.
## Public: `DEFAULT_PORT`, `fsm`, `is_host`, `host(port)`, `join(ip, port)`, `send_reliable`,
## `send_fast`, `send_media`, `poll`, `close`, `is_connected_peer`, `transport_name`, `local_ipv4()`;
## signal `connection_failed(reason)`: a `join()` that never connected (ENet refused / no reply within
## `end_timeout_ms`), since `peer_disconnected` only fires for a peer that was connected.
class_name LanMatchTransport
extends MatchTransport

signal connection_failed(reason: String)

const DEFAULT_PORT: int = 47778
const CH_RELIABLE: int = 0
const CH_FAST: int = 1
const CH_MEDIA: int = 2
const CHANNEL_COUNT: int = 3
const MAX_POLL_EVENTS: int = 64

var fsm: ConnectionFsm
var is_host: bool = false
var bound_port: int = 0

var _enet: ENetConnection = null
var _peer: ENetPacketPeer = null
var _peer_id: String = ""
var _connected: bool = false
var _closed: bool = false
var _connect_deadline_ms: int = -1


func _init(stall_ms: int = 3000, end_ms: int = 8000) -> void:
	fsm = ConnectionFsm.new(stall_ms, end_ms)


## Starts listening on UDP `port` (pass `0` for an ephemeral port in tests).
func host(port: int = DEFAULT_PORT) -> Error:
	close()
	_closed = false
	fsm.reset()
	fsm.transition(ConnectionFsm.State.PERMISSION_GATE, "lan_no_perm_needed")
	_enet = ENetConnection.new()
	var err: Error = _enet.create_host_bound("0.0.0.0", port, 2, CHANNEL_COUNT)
	if err != OK:
		_enet = null
		fsm.transition(ConnectionFsm.State.ENDED, "bind_failed")
		return err
	is_host = true
	bound_port = _enet.get_local_port()
	fsm.transition(ConnectionFsm.State.ADVERTISING, "lan_host_listening")
	return OK


## Connects to a LAN host at `ip:port`.
func join(ip: String, port: int = DEFAULT_PORT) -> Error:
	close()
	_closed = false
	fsm.reset()
	fsm.transition(ConnectionFsm.State.PERMISSION_GATE, "lan_no_perm_needed")
	_enet = ENetConnection.new()
	var err: Error = _enet.create_host(1, CHANNEL_COUNT)
	if err != OK:
		_enet = null
		fsm.transition(ConnectionFsm.State.ENDED, "client_create_failed")
		return err
	is_host = false
	bound_port = _enet.get_local_port()
	fsm.transition(ConnectionFsm.State.SCANNING, "lan_join_start")
	_peer = _enet.connect_to_host(ip, port, CHANNEL_COUNT)
	if _peer == null:
		_enet.destroy()
		_enet = null
		fsm.transition(ConnectionFsm.State.ENDED, "connect_failed")
		return ERR_CANT_CONNECT
	fsm.transition(ConnectionFsm.State.CONNECTING, "lan_connecting")
	_connect_deadline_ms = RealClock.now_ms() + fsm.end_timeout_ms
	return OK


func send_reliable(bytes: PackedByteArray) -> bool:
	if not _connected or _peer == null:
		return false
	return _peer.send(CH_RELIABLE, bytes, ENetPacketPeer.FLAG_RELIABLE) == OK


func send_fast(bytes: PackedByteArray) -> bool:
	if not _connected or _peer == null:
		return false
	return _peer.send(CH_FAST, bytes, 0) == OK


## Unreliable unsequenced channel for droppable media (Face-Cam, T-026b).
func send_media(bytes: PackedByteArray) -> bool:
	if not _connected or _peer == null:
		return false
	return _peer.send(CH_MEDIA, bytes, ENetPacketPeer.FLAG_UNSEQUENCED) == OK


func poll() -> void:
	if _enet == null:
		return
	var handled: int = 0
	while handled < MAX_POLL_EVENTS and _enet != null:
		var ev: Array = _enet.service(0)
		var kind: int = int(ev[0])
		if kind == ENetConnection.EVENT_NONE or kind == ENetConnection.EVENT_ERROR:
			break
		handled += 1
		var peer: ENetPacketPeer = ev[1] as ENetPacketPeer
		var channel: int = int(ev[3])
		if kind == ENetConnection.EVENT_CONNECT:
			_handle_connect(peer)
		elif kind == ENetConnection.EVENT_RECEIVE:
			if peer != null and peer == _peer:
				var pkt: PackedByteArray = peer.get_packet()
				fsm.mark_packet_received()
				packet_received.emit(pkt, channel == CH_RELIABLE)
			elif peer != null:
				peer.get_packet()
		elif kind == ENetConnection.EVENT_DISCONNECT:
			if peer == _peer or _peer == null:
				_handle_disconnect("peer_disconnected")
				break
	if _enet != null and not is_host and not _connected and _connect_deadline_ms >= 0 \
			and RealClock.now_ms() >= _connect_deadline_ms:
		_handle_disconnect("connect_timeout")
	if _enet != null:
		_enet.flush()
		var prev_state: ConnectionFsm.State = fsm.state
		fsm.tick()
		if prev_state != ConnectionFsm.State.ENDED and fsm.state == ConnectionFsm.State.ENDED:
			_handle_disconnect("end_timeout")


func close() -> void:
	if _closed and _enet == null:
		return
	_closed = true
	var was_connected: bool = _connected
	var old_id: String = _peer_id
	_connected = false
	_connect_deadline_ms = -1
	if _peer != null:
		_peer.peer_disconnect_now()
		_peer = null
	if _enet != null:
		_enet.flush()
		_enet.destroy()
		_enet = null
	fsm.on_transport_disconnected("closed")
	if was_connected:
		peer_disconnected.emit(old_id, "closed")


func is_connected_peer() -> bool:
	return _connected


func transport_name() -> String:
	return "lan"


## Best local LAN IPv4 address for display on the Host screen (prefers Wi-Fi 192.168.* over 10.*).
static func local_ipv4() -> String:
	var priv_10: String = ""
	var fallback: String = ""
	for addr: String in IP.get_local_addresses():
		if addr.contains(":") or addr.begins_with("127.") or addr.begins_with("169.254."):
			continue
		if addr.begins_with("192.168."):
			return addr
		if addr.begins_with("10.") and priv_10 == "":
			priv_10 = addr
		elif fallback == "":
			fallback = addr
	return priv_10 if priv_10 != "" else fallback


func _handle_connect(peer: ENetPacketPeer) -> void:
	if _connected:
		peer.peer_disconnect_now()
		return
	_peer = peer
	_peer_id = "%s:%d" % [peer.get_remote_address(), peer.get_remote_port()]
	_connected = true
	_connect_deadline_ms = -1
	if fsm.state == ConnectionFsm.State.ADVERTISING or fsm.state == ConnectionFsm.State.SCANNING:
		fsm.transition(ConnectionFsm.State.CONNECTING, "lan_peer_accepted")
	fsm.transition(ConnectionFsm.State.CONNECTED, "lan_connected")
	peer_connected.emit(_peer_id)


func _handle_disconnect(reason: String) -> void:
	var was_connected: bool = _connected
	var was_joining: bool = not is_host and _connect_deadline_ms >= 0
	var old_id: String = _peer_id
	_connected = false
	_connect_deadline_ms = -1
	_peer = null
	if _enet != null:
		_enet.destroy()
		_enet = null
	fsm.on_transport_disconnected(reason)
	if was_connected:
		peer_disconnected.emit(old_id, reason)
	elif was_joining:
		connection_failed.emit(reason)
