## Binary wire codec for droppable 2P Face-Cam frames (ADR 0020, T-026b).
## Format (little-endian, 11 B header + JPEG):
##   u8 type (0x03), u32 match_id_hash, u16 frame_seq, i16 roll_ddeg (roll_deg * 10),
##   u16 jpeg_len, jpeg_bytes (1..8192 B).
## Public: `HEADER_BYTES`, `MAX_JPEG_BYTES`, `encode(...)`, `decode(bytes)`, `is_newer_seq(...)`.
class_name NetCodecFaceCam
extends RefCounted

const HEADER_BYTES: int = 11
const MAX_JPEG_BYTES: int = 8192


static func encode(match_id_hash: int, frame_seq: int, roll_deg: float,
		jpeg_bytes: PackedByteArray) -> PackedByteArray:
	var n: int = jpeg_bytes.size()
	if n <= 0 or n > MAX_JPEG_BYTES:
		return PackedByteArray()
	var buf := StreamPeerBuffer.new()
	buf.big_endian = false
	buf.put_u8(NetCodec.PacketType.FACE_CAM)
	buf.put_u32(match_id_hash & 0xFFFFFFFF)
	buf.put_u16(frame_seq & 0xFFFF)
	buf.put_16(clampi(roundi(roll_deg * 10.0), -32768, 32767))
	buf.put_u16(n)
	buf.put_data(jpeg_bytes)
	return buf.data_array


## Decodes a `FACE_CAM` packet into `{match_id_hash, frame_seq, roll_deg, jpeg}` or `{}` on error.
static func decode(bytes: PackedByteArray) -> Dictionary:
	if bytes.size() < HEADER_BYTES or int(bytes[0]) != NetCodec.PacketType.FACE_CAM:
		return {}
	var buf := StreamPeerBuffer.new()
	buf.big_endian = false
	buf.data_array = bytes
	buf.get_u8()  # type
	var mid: int = buf.get_u32()
	var seq: int = buf.get_u16()
	var roll_ddeg: int = buf.get_16()
	var jpeg_len: int = buf.get_u16()
	if jpeg_len <= 0 or jpeg_len > MAX_JPEG_BYTES or bytes.size() < HEADER_BYTES + jpeg_len:
		return {}
	var jpeg: PackedByteArray = bytes.slice(HEADER_BYTES, HEADER_BYTES + jpeg_len)
	return {
		"match_id_hash": mid,
		"frame_seq": seq,
		"roll_deg": float(roll_ddeg) * 0.1,
		"jpeg": jpeg,
	}


## Wrap-safe u16 sequence comparison (`seq` strictly newer than `last_seq`).
static func is_newer_seq(seq: int, last_seq: int) -> bool:
	if last_seq < 0:
		return true
	var diff: int = (seq - last_seq) & 0xFFFF
	return diff > 0 and diff < 0x8000
