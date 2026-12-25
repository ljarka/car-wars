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
const TYPE_HELLO: String = "hello"
const TYPE_LOBBY_STATE: String = "lobby_state"
const TYPE_MATCH_START: String = "match_start"
const TYPE_REJECT: String = "reject"
const TYPE_REMATCH_VOTE: String = "rematch_vote"
const TYPE_LEAVE_LOBBY: String = "leave_lobby"
const TYPE_LINK_QUALITY: String = "link_quality"
const PROTOCOL_VERSION: int = NetCodec.PROTOCOL_VERSION
const REJECT_REASONS: PackedStringArray = [
	"incompatible_protocol", "incompatible_tuning_schema", "incompatible_tuning_defaults",
	"incompatible_session_tuning", "lobby_full", "cancelled", "incompatible_vehicle_pack",
]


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
	elif msg_type == TYPE_HELLO:
		if not _validate_hello(msg):
			return {}
	elif msg_type == TYPE_MATCH_START:
		if not _validate_match_start(msg):
			return {}
	elif msg_type == TYPE_LOBBY_STATE:
		if not _validate_lobby_state(msg):
			return {}
	elif msg_type == TYPE_REJECT:
		if not msg.get("reason") is String or str(msg["reason"]) == "":
			return {}
	elif msg_type == TYPE_LINK_QUALITY:
		if not _validate_link_quality(msg):
			return {}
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


## `hello` (T-022): protocol + tuning hashes, checked before any lobby/match message.
static func encode_hello(app: String, player_name: String, schema_hash: String,
		defaults_hash: String) -> PackedByteArray:
	return encode_message(TYPE_HELLO, {"protocol_version": PROTOCOL_VERSION, "app": app,
		"name": player_name, "sim_schema_hash": schema_hash, "sim_defaults_hash": defaults_hash})


## `match_start` (T-022): Host-generated non-zero hex `match_id`, arena, cars, seed, `sim`-only
## `tuning_diff` and the Host's effective `sim_config_hash` (specs/networking.md §4.1, §4.3);
## `pack_hash` ([Host car, Guest car]) only when a car is a vehicle pack (T-027c); `bots` (their
## cars) only in co-op (T-059).
static func encode_match_start(match_id: String, arena: String, host_car: String,
		guest_car: String, seed: int, tuning_diff: Dictionary,
		sim_config_hash: String, pack_hash: PackedStringArray = PackedStringArray(),
		bots: PackedStringArray = PackedStringArray()) -> PackedByteArray:
	var body: Dictionary = {"match_id": match_id, "arena": arena,
		"host_car": host_car, "guest_car": guest_car, "seed": seed,
		"tuning_diff": tuning_diff, "sim_config_hash": sim_config_hash}
	if not pack_hash.is_empty():
		body["pack_hash"] = Array(pack_hash)
	if not bots.is_empty():
		body["bots"] = Array(bots)
	return encode_message(TYPE_MATCH_START, body)


## `pack_spec` (the sender's own car, T-027c) is only sent when that car is a vehicle pack; `mode`:
## `{coop, bot_level}` (`LobbyMode`, T-059).
static func encode_lobby_state(host_car: String, guest_car: String, arena: String,
		host_ready: bool, guest_ready: bool, optimizing: bool = false,
		pack_spec: Dictionary = {}, mode: Dictionary = {}) -> PackedByteArray:
	var body: Dictionary = {"host_car": host_car, "guest_car": guest_car,
		"arena": arena, "host_ready": host_ready, "guest_ready": guest_ready,
		"optimizing": optimizing}
	if not pack_spec.is_empty():
		body["pack_spec"] = pack_spec
	body.merge(mode)
	return encode_message(TYPE_LOBBY_STATE, body)


static func encode_reject(reason: String) -> PackedByteArray:
	return encode_message(TYPE_REJECT, {"reason": reason})


## Adaptive degradation telemetry (T-024): peer shares its local degradation stage & metrics.
static func encode_link_quality(stage: int, rtt_p95_ms: float, drop_pct: float) -> PackedByteArray:
	return encode_message(TYPE_LINK_QUALITY, {
		"stage": clampi(stage, 0, 3),
		"rtt_p95_ms": rtt_p95_ms,
		"drop_pct": drop_pct,
	})


## Random non-zero `u32` hex string; a fresh value on every rematch (specs/networking.md §4.1).
static func random_match_id() -> String:
	return "%08x" % (randi() | 1)


static func match_id_valid(id: String) -> bool:
	if id.is_empty() or id == "0" or id.length() > 8:
		return false
	for c: String in id:
		if not "0123456789abcdef".contains(c):
			return false
	return true


static func _validate_hello(msg: Dictionary) -> bool:
	if not _is_finite_number(msg.get("protocol_version")):
		return false
	msg["protocol_version"] = roundi(float(msg["protocol_version"]))
	for key: String in ["app", "name", "sim_schema_hash", "sim_defaults_hash"]:
		if not msg.get(key) is String or str(msg[key]) == "":
			return false
	return true


static func _validate_match_start(msg: Dictionary) -> bool:
	if not msg.get("match_id") is String or not match_id_valid(str(msg["match_id"])):
		return false
	for key: String in ["arena", "host_car", "guest_car", "sim_config_hash"]:
		if not msg.get(key) is String or str(msg[key]) == "":
			return false
	if not _is_finite_number(msg.get("seed")):
		return false
	msg["seed"] = roundi(float(msg["seed"]))
	if not msg.get("tuning_diff") is Dictionary:
		return false
	if msg.has("bots") and not _is_string_pair(msg["bots"]):
		return false
	return not msg.has("pack_hash") or _is_string_pair(msg["pack_hash"])


static func _is_string_pair(value: Variant) -> bool:
	if not value is Array or (value as Array).size() != 2:
		return false
	return (value as Array).all(func(v: Variant) -> bool: return v is String)


static func _validate_lobby_state(msg: Dictionary) -> bool:
	for key: String in ["host_car", "guest_car", "arena"]:
		if not msg.get(key) is String:
			return false
	for key: String in ["host_ready", "guest_ready"]:
		if not msg.get(key) is bool:
			return false
	for key: String in ["optimizing", "coop"]:
		if msg.has(key) and not msg[key] is bool:
			return false
	if msg.has("bot_level") and not _is_finite_number(msg["bot_level"]):
		return false
	return true


static func _validate_link_quality(msg: Dictionary) -> bool:
	for key: String in ["stage", "rtt_p95_ms", "drop_pct"]:
		if not _is_finite_number(msg.get(key)):
			return false
	msg["stage"] = clampi(roundi(float(msg["stage"])), 0, 3)
	msg["rtt_p95_ms"] = maxf(0.0, float(msg["rtt_p95_ms"]))
	msg["drop_pct"] = clampf(float(msg["drop_pct"]), 0.0, 100.0)
	return true
