## Wire-protocol constants and shared framing helpers (specs/networking.md §4, ADR 0012).
## Pure `RefCounted` helper in `game/core/`; split across `net_codec_{input,snapshot,reliable}.gd`
## to stay well under the 300-line cap (ADR 0008).
## Public: `PacketType`, `PROTOCOL_VERSION`, `MAX_RELIABLE_BYTES`, `packet_type(bytes)`,
## `match_id_hash(match_id)`, `batch_size_for_hz(send_hz)`.
class_name NetCodec
extends RefCounted

const PROTOCOL_VERSION: int = 1
const MAX_RELIABLE_BYTES: int = 30000
const MIN_INPUT_BATCH: int = 4
const MAX_INPUT_BATCH: int = 12
const SIM_TICK_HZ: float = 60.0

enum PacketType {
	UNKNOWN = 0x00,
	INPUT = 0x01,
	SNAPSHOT = 0x02,
	FACE_CAM = 0x03,
	RELIABLE_JSON = 0x10,
}


## First framing byte (`PacketType.UNKNOWN` on empty payload).
static func packet_type(bytes: PackedByteArray) -> int:
	if bytes.is_empty():
		return PacketType.UNKNOWN
	return int(bytes[0])


## Low 32 bits of a hex `match_id` (or deterministic FNV-1a hash if non-hex).
static func match_id_hash(match_id: String) -> int:
	var trimmed: String = match_id.strip_edges()
	if trimmed.is_valid_hex_number(false):
		return trimmed.hex_to_int() & 0xFFFFFFFF
	var h: int = 0x811C9DC5
	for b: int in trimmed.to_utf8_buffer():
		h = ((h ^ b) * 0x01000193) & 0xFFFFFFFF
	return h


## Redundant batch size `n = clamp(2 * ceil(60 / send_hz), 4, 12)` (networking §4.2).
static func batch_size_for_hz(send_hz: int) -> int:
	var hz: int = maxi(send_hz, 1)
	var needed: int = 2 * ceili(SIM_TICK_HZ / float(hz))
	return clampi(needed, MIN_INPUT_BATCH, MAX_INPUT_BATCH)
