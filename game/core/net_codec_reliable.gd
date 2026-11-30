## Reliable JSON framing codec (prefix `0x10`, UTF-8 JSON with `full_precision = true`,
## max 30 000 B; specs/networking.md §4.1). Handles `ping`, `pong`, `combat_event` (via
## `SimEventSchema`), and control messages (`hello`, `lobby_state`, `match_start`, `reject`, ...).
## Shared append-only file (ADR 0008). Pure `RefCounted`.
## Public: `encode_message(type, body)`, `decode_message(bytes)`, `encode_ping(seq, ts_ms)`,
## `encode_pong(seq, ts_ms)`, `encode_combat_event(envelope)`, `decode_combat_event(msg)`.
class_name NetCodecReliable
extends RefCounted

const TYPE_PING: String = "ping"
const TYPE_PONG: String = "pong"
const TYPE_COMBAT_EVENT: String = "combat_event"


## Encodes `{ "type": msg_type, ...body }` with `0x10` prefix. Returns empty if > 30 000 B.
static func encode_message(msg_type: String, body: Dictionary = {}) -> PackedByteArray:
	var payload: Dictionary = body.duplicate(true)
	payload["type"] = msg_type
	var text: String = JSON.stringify(payload, "", true, true)
	var utf8: PackedByteArray = text.to_utf8_buffer()
	var frame_size: int = 1 + utf8.size()
	if frame_size > NetCodec.MAX_RELIABLE_BYTES:
		push_error("NetCodecReliable: frame %d B exceeds max %d B" % [
			frame_size, NetCodec.MAX_RELIABLE_BYTES])
		return PackedByteArray()
	var out: PackedByteArray = PackedByteArray()
	out.resize(frame_size)
	out[0] = NetCodec.PacketType.RELIABLE_JSON
	for i: int in utf8.size():
		out[1 + i] = utf8[i]
	return out


## Decodes a `0x10`-prefixed JSON frame into a Dictionary with a non-empty `"type"` string.
## Automatically normalizes `combat_event` payloads through `SimEventSchema.parse_envelope`.
static func decode_message(bytes: PackedByteArray) -> Dictionary:
	if bytes.size() < 2 or bytes.size() > NetCodec.MAX_RELIABLE_BYTES:
		return {}
	if bytes[0] != NetCodec.PacketType.RELIABLE_JSON:
		return {}
	var text: String = bytes.slice(1).get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		return {}
	var msg: Dictionary = parsed
	if not msg.has("type") or not msg["type"] is String or str(msg["type"]) == "":
		return {}
	var msg_type: String = str(msg["type"])
	if msg_type == TYPE_PING or msg_type == TYPE_PONG:
		if not msg.has("seq") or not msg.has("ts_ms"):
			return {}
		if not _is_finite_number(msg["seq"]) or not _is_finite_number(msg["ts_ms"]):
			return {}
		var seq: float = float(msg["seq"])
		var ts_ms: float = float(msg["ts_ms"])
		if seq < 0.0 or ts_ms < 0.0:
			return {}
		msg["seq"] = roundi(seq)
		msg["ts_ms"] = roundi(ts_ms)
	elif msg_type == TYPE_COMBAT_EVENT:
		var env: Dictionary = SimEventSchema.parse_envelope(msg)
		if env.is_empty():
			return {}
		env["type"] = TYPE_COMBAT_EVENT
		return env
	return msg


static func encode_ping(seq: int, ts_ms: int) -> PackedByteArray:
	return encode_message(TYPE_PING, {"seq": seq, "ts_ms": ts_ms})


static func encode_pong(seq: int, ts_ms: int) -> PackedByteArray:
	return encode_message(TYPE_PONG, {"seq": seq, "ts_ms": ts_ms})


## Encodes a `SimEventSchema` envelope (`match_id`, `event_seq`, `sim_tick`, `kind`, `data`).
static func encode_combat_event(envelope: Dictionary) -> PackedByteArray:
	return encode_message(TYPE_COMBAT_EVENT, SimEventSchema.envelope_to_wire(envelope))


## Extracts the normalized `SimEventSchema` envelope from a decoded `combat_event` message.
static func decode_combat_event(msg: Dictionary) -> Dictionary:
	if str(msg.get("type", "")) != TYPE_COMBAT_EVENT:
		return {}
	return SimEventSchema.parse_envelope(msg)


static func _is_finite_number(value: Variant) -> bool:
	if not (value is int or value is float):
		return false
	return is_finite(float(value))
