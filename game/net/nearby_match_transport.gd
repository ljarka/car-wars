## Google Play Services Nearby Connections implementation of `MatchTransport` (ADR 0004, T-009).
## Talks only to `AndroidBridge`. Drives `ConnectionFsm` including `PERMISSION_GATE`, enforces
## backpressure drops on fast packets, and drops Face-Cam media when `in_flight >= MEDIA_MAX_IN_FLIGHT`.
## Public: `fsm`, `bandwidth_quality`, `backpressure_drops`, `start_advertising(name, instance_id)`,
## `start_scanning()`, `connect_to_host(endpoint_id, local_name)`, `send_reliable`, `send_fast`,
## `send_media`, `poll`, `close`, `is_connected_peer`, `transport_name`,
## signals `host_found(endpoint_id, host_name, instance_id)`, `host_lost(endpoint_id)`,
## `bandwidth_changed(quality)`, `connection_error(reason)`.
class_name NearbyMatchTransport
extends MatchTransport

signal host_found(endpoint_id: String, host_name: String, instance_id: String)
signal host_lost(endpoint_id: String)
signal bandwidth_changed(quality: int)
signal connection_error(reason: String)

const MEDIA_MAX_IN_FLIGHT: int = 2

var fsm: ConnectionFsm
var bandwidth_quality: int = 0
var backpressure_drops: int = 0

var _connected: bool = false
var _peer_id: String = ""
var _bound: bool = false


func _init(stall_ms: int = 3000, end_ms: int = 8000) -> void:
	fsm = ConnectionFsm.new(stall_ms, end_ms)
	fsm.on_log = _on_fsm_log


func start_advertising(player_name: String, instance_id: String) -> bool:
	if AndroidBridge == null or not AndroidBridge.is_available():
		return false
	if _connected:
		close()
	_bind_bridge()
	if Tuning != null:
		AndroidBridge.set_nearby_max_in_flight(Tuning.get_int("net.nearby_max_in_flight"))
	fsm.reset()
	fsm.transition(ConnectionFsm.State.PERMISSION_GATE, "nearby_perm_check")
	if not AndroidBridge.has_wireless_permissions():
		return false
	fsm.transition(ConnectionFsm.State.ADVERTISING, "nearby_advertising")
	AndroidBridge.start_advertising("%s|%s" % [player_name, instance_id])
	return true


func start_scanning() -> bool:
	if AndroidBridge == null or not AndroidBridge.is_available():
		return false
	if _connected:
		close()
	_bind_bridge()
	if Tuning != null:
		AndroidBridge.set_nearby_max_in_flight(Tuning.get_int("net.nearby_max_in_flight"))
	fsm.reset()
	fsm.transition(ConnectionFsm.State.PERMISSION_GATE, "nearby_perm_check")
	if not AndroidBridge.has_wireless_permissions():
		return false
	fsm.transition(ConnectionFsm.State.SCANNING, "nearby_scanning")
	AndroidBridge.start_discovery()
	return true


func connect_to_host(endpoint_id: String, local_name: String) -> void:
	if AndroidBridge == null or not AndroidBridge.is_available():
		return
	_bind_bridge()
	fsm.transition(ConnectionFsm.State.CONNECTING, "nearby_request_connect")
	AndroidBridge.connect_to_host(endpoint_id, local_name)


func send_reliable(bytes: PackedByteArray) -> bool:
	if not _connected or AndroidBridge == null:
		return false
	return AndroidBridge.send_nearby_packet(bytes, true)


func send_fast(bytes: PackedByteArray) -> bool:
	if not _connected or AndroidBridge == null:
		return false
	var ok: bool = AndroidBridge.send_nearby_packet(bytes, false)
	if not ok:
		backpressure_drops += 1
		if FlightLog != null and (backpressure_drops <= 5 or backpressure_drops % 20 == 0):
			FlightLog.note(FlightRecorder.Category.NET, "backpressure_drop count=%d" % backpressure_drops)
	return ok


## Droppable Face-Cam media: send while Nearby queue has headroom for gameplay packets (`in_flight < 2`).
func send_media(bytes: PackedByteArray) -> bool:
	if not _connected or AndroidBridge == null:
		return false
	if AndroidBridge.get_in_flight_payloads() >= MEDIA_MAX_IN_FLIGHT:
		return false
	return AndroidBridge.send_nearby_packet(bytes, false)


func poll() -> void:
	if not _connected:
		return
	var prev: ConnectionFsm.State = fsm.state
	fsm.tick()
	if prev != ConnectionFsm.State.ENDED and fsm.state == ConnectionFsm.State.ENDED:
		close()


func close() -> void:
	var was_connected: bool = _connected
	var old_id: String = _peer_id
	_connected = false
	_peer_id = ""
	if AndroidBridge != null and AndroidBridge.is_available():
		AndroidBridge.disconnect_nearby()
	_unbind_bridge()
	fsm.on_transport_disconnected("closed")
	if was_connected:
		peer_disconnected.emit(old_id, "closed")


func is_connected_peer() -> bool:
	return _connected


func transport_name() -> String:
	return "nearby"


static func split_endpoint_name(raw: String) -> Dictionary:
	var idx: int = raw.rfind("|")
	if idx <= 0:
		return {"name": raw, "id": raw}
	return {"name": raw.substr(0, idx), "id": raw.substr(idx + 1)}


func _bind_bridge() -> void:
	if _bound or AndroidBridge == null:
		return
	_bound = true
	AndroidBridge.host_found.connect(_on_host_found)
	AndroidBridge.host_lost.connect(_on_host_lost)
	AndroidBridge.peer_connected.connect(_on_peer_connected)
	AndroidBridge.peer_disconnected.connect(_on_peer_disconnected)
	AndroidBridge.packet_received.connect(_on_packet_received)
	AndroidBridge.bandwidth_changed.connect(_on_bandwidth_changed)
	AndroidBridge.connection_error.connect(_on_connection_error)


func _unbind_bridge() -> void:
	if not _bound or AndroidBridge == null:
		return
	_bound = false
	AndroidBridge.host_found.disconnect(_on_host_found)
	AndroidBridge.host_lost.disconnect(_on_host_lost)
	AndroidBridge.peer_connected.disconnect(_on_peer_connected)
	AndroidBridge.peer_disconnected.disconnect(_on_peer_disconnected)
	AndroidBridge.packet_received.disconnect(_on_packet_received)
	AndroidBridge.bandwidth_changed.disconnect(_on_bandwidth_changed)
	AndroidBridge.connection_error.disconnect(_on_connection_error)


func _on_host_found(endpoint_id: String, raw_name: String) -> void:
	var parts: Dictionary = split_endpoint_name(raw_name)
	host_found.emit(endpoint_id, str(parts["name"]), str(parts["id"]))


func _on_host_lost(endpoint_id: String) -> void:
	host_lost.emit(endpoint_id)


func _on_peer_connected(endpoint_id: String, _peer_name: String) -> void:
	_connected = true
	_peer_id = endpoint_id
	backpressure_drops = 0
	if fsm.state == ConnectionFsm.State.ADVERTISING or fsm.state == ConnectionFsm.State.SCANNING:
		fsm.transition(ConnectionFsm.State.CONNECTING, "nearby_accepted")
	fsm.transition(ConnectionFsm.State.CONNECTED, "nearby_connected")
	peer_connected.emit(endpoint_id)


func _on_peer_disconnected(endpoint_id: String) -> void:
	if not _connected:
		return
	_connected = false
	_peer_id = ""
	fsm.on_transport_disconnected("peer_disconnected")
	peer_disconnected.emit(endpoint_id, "peer_disconnected")


func _on_packet_received(bytes: PackedByteArray) -> void:
	fsm.mark_packet_received()
	var is_rel: bool = NetCodec.packet_type(bytes) == NetCodec.PacketType.RELIABLE_JSON
	packet_received.emit(bytes, is_rel)


func _on_bandwidth_changed(quality: int) -> void:
	bandwidth_quality = quality
	bandwidth_changed.emit(quality)


func _on_connection_error(reason: String) -> void:
	if FlightLog != null:
		FlightLog.note(FlightRecorder.Category.NET, "nearby_error %s" % reason)
	connection_error.emit(reason)


func _on_fsm_log(event: String, data: Dictionary) -> void:
	if FlightLog != null:
		FlightLog.note(FlightRecorder.Category.NET, "%s %s" % [event, JSON.stringify(data)])
