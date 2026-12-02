## Binary codec for `InputPacket` (Guest -> Host, `12 + 4*n` bytes, `n = 1..12`, max 60 B;
## specs/networking.md §4.2). Little-endian `StreamPeerBuffer`. Pure `RefCounted`.
## Public: `HEADER_BYTES`, `ENTRY_BYTES`, `FOOTER_BYTES`, `expected_size(n)`,
## `encode(match_id_hash, newest_seq, inputs) -> PackedByteArray`, `decode(bytes) -> Dictionary`.
class_name NetCodecInput
extends RefCounted

const HEADER_BYTES: int = 10
const ENTRY_BYTES: int = 4
const FOOTER_BYTES: int = 3
const FLAG_FIRE_HELD: int = 1 << 0
const STEER_SCALE: float = 1000.0
const THROTTLE_SCALE: float = 100.0


static func expected_size(count: int) -> int:
	return HEADER_BYTES + ENTRY_BYTES * count + FOOTER_BYTES


## Encodes 1..12 consecutive `PlayerInput`s ending at `newest_seq` (oldest first).
## One-shot counters are taken from the newest entry (wrapping u8).
static func encode(match_id_hash: int, newest_seq: int, inputs: Array[PlayerInput]) -> PackedByteArray:
	var n: int = inputs.size()
	if n < 1 or n > NetCodec.MAX_INPUT_BATCH:
		push_error("NetCodecInput.encode: count %d out of 1..%d" % [n, NetCodec.MAX_INPUT_BATCH])
		return PackedByteArray()
	var peer: StreamPeerBuffer = StreamPeerBuffer.new()
	peer.big_endian = false
	peer.put_u8(NetCodec.PacketType.INPUT)
	peer.put_u32(match_id_hash & 0xFFFFFFFF)
	peer.put_u32(newest_seq & 0xFFFFFFFF)
	peer.put_u8(n)
	for inp: PlayerInput in inputs:
		var steer_pm: int = clampi(roundi(inp.steer * STEER_SCALE), -1000, 1000)
		var throttle: int = clampi(roundi(inp.throttle * THROTTLE_SCALE), -100, 100)
		var flags: int = FLAG_FIRE_HELD if inp.fire_held else 0
		peer.put_16(steer_pm)
		peer.put_8(throttle)
		peer.put_u8(flags)
	var newest: PlayerInput = inputs[n - 1]
	peer.put_u8(newest.boost_counter & 0xFF)
	peer.put_u8(newest.special_counter & 0xFF)
	peer.put_u8(newest.weapon_cycle_counter & 0xFF)
	return peer.data_array


## Decodes `InputPacket` into `{match_id_hash, newest_seq, inputs: Array[PlayerInput],
## boost_counter, special_counter}`. Empty dictionary on malformed payload.
static func decode(bytes: PackedByteArray) -> Dictionary:
	if bytes.size() < expected_size(1) or bytes[0] != NetCodec.PacketType.INPUT:
		return {}
	var peer: StreamPeerBuffer = StreamPeerBuffer.new()
	peer.big_endian = false
	peer.data_array = bytes
	var _ptype: int = peer.get_u8()
	var mid_hash: int = peer.get_u32()
	var newest_seq: int = peer.get_u32()
	var n: int = peer.get_u8()
	if n < 1 or n > NetCodec.MAX_INPUT_BATCH or bytes.size() != expected_size(n):
		return {}
	var inputs: Array[PlayerInput] = []
	for i: int in n:
		var inp: PlayerInput = PlayerInput.new()
		inp.steer = float(clampi(peer.get_16(), -1000, 1000)) / STEER_SCALE
		inp.throttle = float(clampi(peer.get_8(), -100, 100)) / THROTTLE_SCALE
		var flags: int = peer.get_u8()
		inp.fire_held = (flags & FLAG_FIRE_HELD) != 0
		inputs.append(inp)
	var boost_c: int = peer.get_u8()
	var special_c: int = peer.get_u8()
	var cycle_c: int = peer.get_u8()
	for inp: PlayerInput in inputs:
		inp.boost_counter = boost_c
		inp.special_counter = special_c
		inp.weapon_cycle_counter = cycle_c
	return {
		"match_id_hash": mid_hash,
		"newest_seq": newest_seq,
		"inputs": inputs,
		"boost_counter": boost_c,
		"special_counter": special_c,
		"weapon_cycle_counter": cycle_c,
	}
