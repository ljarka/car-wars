## Low-priority 2P Face-Cam stream over `MatchTransport` (ADR 0020, T-026b).
## Runs with `PROCESS_MODE_ALWAYS`. Sends `NetCodecFaceCam` (`0x03`) packets on a droppable media
## channel without ever blocking gameplay inputs/snapshots, and steps down FPS (`15 -> 8 -> 4 -> 2`)
## when RTT or send failures indicate link pressure.
## Public: `FPS_LADDER`, `current_fps`, `share_enabled`, `frames_sent`, `frames_received`,
## `frames_dropped`, `setup(transport, match_id, rtt_provider)`, `teardown()`,
## `push_local_frame(jpeg_bytes, roll_deg)`, `update_link_health(rtt_ms, send_ok)`,
## signal `opponent_frame_received(jpeg_bytes, roll_deg)`.
class_name FaceCamStream
extends Node

signal opponent_frame_received(jpeg_bytes: PackedByteArray, roll_deg: float)

const FPS_LADDER: PackedInt32Array = [15, 8, 4, 2]
const DEGRADE_RTT_MS: float = 120.0
const RECOVER_RTT_MS: float = 70.0
const DEGRADE_HOLD_MS: int = 1500
const RECOVER_HOLD_MS: int = 4000

var share_enabled: bool = true
var current_fps: int = 15
var frames_sent: int = 0
var frames_received: int = 0
var frames_dropped: int = 0
var last_rx_ms: int = 0

var _transport: MatchTransport = null
var _match_id_hash: int = 0
var _rtt_provider: Callable = Callable()
var _active: bool = false
var _send_seq: int = 0
var _last_rx_seq: int = -1
var _last_send_ms: int = -1000000
var _rung: int = 0
var _pressure_since_ms: int = -1
var _healthy_since_ms: int = -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func setup(transport: MatchTransport, match_id: String = "1",
		rtt_provider: Callable = Callable()) -> void:
	teardown()
	_transport = transport
	_match_id_hash = NetCodec.match_id_hash(match_id)
	_rtt_provider = rtt_provider
	_send_seq = 0
	_last_rx_seq = -1
	_last_send_ms = -1000000
	_rung = 0
	_pressure_since_ms = -1
	_healthy_since_ms = -1
	frames_sent = 0
	frames_received = 0
	frames_dropped = 0
	last_rx_ms = 0
	share_enabled = bool(Tuning.get_value("facecam.share_in_2p")) if Tuning != null else true
	current_fps = _effective_fps()
	if _transport != null and not _transport.packet_received.is_connected(_on_packet_received):
		_transport.packet_received.connect(_on_packet_received)
	_active = true


func teardown() -> void:
	if not _active:
		return
	_active = false
	if _transport != null and _transport.packet_received.is_connected(_on_packet_received):
		_transport.packet_received.disconnect(_on_packet_received)
	_transport = null
	_rtt_provider = Callable()


## Sends a local cropped JPEG frame if sharing is enabled and the adaptive FPS interval elapsed.
func push_local_frame(jpeg_bytes: PackedByteArray, roll_deg: float = 0.0) -> bool:
	if not _active or not share_enabled or _transport == null or not _transport.is_connected_peer():
		return false
	var now: int = RealClock.now_ms()
	var rtt: float = float(_rtt_provider.call()) if _rtt_provider.is_valid() else 0.0
	var fps: int = _effective_fps()
	current_fps = fps
	var min_interval_ms: int = int(1000.0 / float(maxi(fps, 1)))
	if now - _last_send_ms < min_interval_ms:
		return false
	var pkt: PackedByteArray = NetCodecFaceCam.encode(_match_id_hash, _send_seq, roll_deg, jpeg_bytes)
	if pkt.is_empty():
		frames_dropped += 1
		return false
	var ok: bool = false
	if _transport.has_method("send_media"):
		ok = bool(_transport.call("send_media", pkt))
	else:
		ok = _transport.send_fast(pkt)
	update_link_health(rtt, ok)
	if ok:
		_send_seq = (_send_seq + 1) & 0xFFFF
		_last_send_ms = now
		frames_sent += 1
	else:
		frames_dropped += 1
	return ok


## Evaluates link pressure on `RealClock` and steps `current_fps` down/up along `FPS_LADDER`.
func update_link_health(rtt_ms: float, send_ok: bool) -> int:
	var now: int = RealClock.now_ms()
	var pressured: bool = (not send_ok) or rtt_ms >= DEGRADE_RTT_MS
	if pressured:
		_healthy_since_ms = -1
		if _pressure_since_ms < 0:
			_pressure_since_ms = now
		elif now - _pressure_since_ms >= DEGRADE_HOLD_MS and _rung < FPS_LADDER.size() - 1:
			_rung += 1
			_pressure_since_ms = now
	elif rtt_ms <= RECOVER_RTT_MS:
		_pressure_since_ms = -1
		if _healthy_since_ms < 0:
			_healthy_since_ms = now
		elif now - _healthy_since_ms >= RECOVER_HOLD_MS and _rung > 0:
			_rung -= 1
			_healthy_since_ms = now
	else:
		_pressure_since_ms = -1
		_healthy_since_ms = -1
	current_fps = _effective_fps()
	return current_fps


func _effective_fps() -> int:
	var cap: int = int(Tuning.get_value("facecam.target_fps")) if Tuning != null else 15
	return mini(cap, FPS_LADDER[clampi(_rung, 0, FPS_LADDER.size() - 1)])


func _on_packet_received(bytes: PackedByteArray, _reliable: bool) -> void:
	if not _active or NetCodec.packet_type(bytes) != NetCodec.PacketType.FACE_CAM:
		return
	var decoded: Dictionary = NetCodecFaceCam.decode(bytes)
	if decoded.is_empty():
		return
	if int(decoded["match_id_hash"]) != _match_id_hash:
		return
	var seq: int = int(decoded["frame_seq"])
	if not NetCodecFaceCam.is_newer_seq(seq, _last_rx_seq):
		return
	_last_rx_seq = seq
	last_rx_ms = RealClock.now_ms()
	frames_received += 1
	opponent_frame_received.emit(decoded["jpeg"] as PackedByteArray, float(decoded["roll_deg"]))
