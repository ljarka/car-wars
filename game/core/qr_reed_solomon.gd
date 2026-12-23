## QR Code Reed-Solomon & byte-mode codeword encoder (ISO/IEC 18004, Versions 1–14, ECC Level M).
## Pure `RefCounted` helper used by `QrEncoder`: builds GF(256) tables, picks the smallest version
## that fits the UTF-8 payload (up to 362 bytes), splits into RS blocks, and interleaves codewords.
## Public: `MAX_VERSION`, `version_info(v)`, `pick_version(byte_len)`, `encode_codewords(bytes, v)`.
class_name QrReedSolomon
extends RefCounted

const MAX_VERSION: int = 14
const GF_POLY: int = 0x11D

# Per version 1..14 (index = version - 1) for ECC level M:
# [total_cw, ec_per_block, g1_blocks, g1_data, g2_blocks, g2_data, align_coords]
const VERSIONS: Array = [
	[26, 10, 1, 16, 0, 0, []],
	[44, 16, 1, 28, 0, 0, [6, 18]],
	[70, 26, 1, 44, 0, 0, [6, 22]],
	[100, 18, 2, 32, 0, 0, [6, 26]],
	[134, 24, 2, 43, 0, 0, [6, 30]],
	[172, 16, 4, 27, 0, 0, [6, 34]],
	[196, 18, 4, 31, 0, 0, [6, 22, 38]],
	[242, 22, 2, 38, 2, 39, [6, 24, 42]],
	[292, 22, 3, 36, 2, 37, [6, 26, 46]],
	[346, 26, 4, 43, 1, 44, [6, 28, 50]],
	[404, 30, 1, 50, 4, 51, [6, 30, 54]],
	[466, 22, 6, 36, 2, 37, [6, 32, 58]],
	[532, 22, 8, 37, 1, 38, [6, 34, 62]],
	[581, 24, 4, 40, 5, 41, [6, 26, 46, 66]],
]

static var _gf_exp: PackedInt32Array = PackedInt32Array()
static var _gf_log: PackedInt32Array = PackedInt32Array()


static func version_info(version: int) -> Array:
	if version < 1 or version > MAX_VERSION:
		return []
	return VERSIONS[version - 1]


static func data_capacity_bytes(version: int) -> int:
	var info: Array = version_info(version)
	if info.is_empty():
		return 0
	var total_data_cw: int = int(info[2]) * int(info[3]) + int(info[4]) * int(info[5])
	var hdr_bits: int = 12 if version <= 9 else 20
	return (total_data_cw * 8 - hdr_bits) / 8


static func pick_version(byte_len: int) -> int:
	if byte_len <= 0:
		return 0
	for v: int in range(1, MAX_VERSION + 1):
		if byte_len <= data_capacity_bytes(v):
			return v
	return 0


static func encode_codewords(payload: PackedByteArray, version: int) -> PackedByteArray:
	var info: Array = version_info(version)
	if info.is_empty():
		return PackedByteArray()
	var ec_len: int = int(info[1])
	var g1_blocks: int = int(info[2])
	var g1_data: int = int(info[3])
	var g2_blocks: int = int(info[4])
	var g2_data: int = int(info[5])
	var total_data_cw: int = g1_blocks * g1_data + g2_blocks * g2_data
	var data_cw: PackedByteArray = _build_data_codewords(payload, version, total_data_cw)
	var data_blocks: Array[PackedByteArray] = []
	var ec_blocks: Array[PackedByteArray] = []
	var offset: int = 0
	for _i: int in range(g1_blocks):
		var blk: PackedByteArray = data_cw.slice(offset, offset + g1_data)
		data_blocks.append(blk)
		ec_blocks.append(_rs_remainder(blk, ec_len))
		offset += g1_data
	for _i: int in range(g2_blocks):
		var blk: PackedByteArray = data_cw.slice(offset, offset + g2_data)
		data_blocks.append(blk)
		ec_blocks.append(_rs_remainder(blk, ec_len))
		offset += g2_data
	return _interleave(data_blocks, ec_blocks, maxi(g1_data, g2_data), ec_len)


static func _build_data_codewords(payload: PackedByteArray, version: int,
		total_data_cw: int) -> PackedByteArray:
	var bits: Array[int] = []
	_append_bits(bits, 0b0100, 4)  # Byte mode
	_append_bits(bits, payload.size(), 8 if version <= 9 else 16)
	for b: int in payload:
		_append_bits(bits, b, 8)
	var cap_bits: int = total_data_cw * 8
	var term: int = mini(4, cap_bits - bits.size())
	_append_bits(bits, 0, term)
	while bits.size() % 8 != 0:
		bits.append(0)
	var out: PackedByteArray = PackedByteArray()
	out.resize(total_data_cw)
	var idx: int = 0
	while idx * 8 < bits.size():
		var val: int = 0
		for j: int in range(8):
			val = (val << 1) | bits[idx * 8 + j]
		out[idx] = val
		idx += 1
	var pad_idx: int = 0
	while idx < total_data_cw:
		out[idx] = 0xEC if (pad_idx % 2) == 0 else 0x11
		idx += 1
		pad_idx += 1
	return out


static func _append_bits(bits: Array[int], val: int, count: int) -> void:
	for i: int in range(count - 1, -1, -1):
		bits.append((val >> i) & 1)


static func _interleave(data_blocks: Array[PackedByteArray], ec_blocks: Array[PackedByteArray],
		max_data: int, ec_len: int) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	for i: int in range(max_data):
		for blk: PackedByteArray in data_blocks:
			if i < blk.size():
				out.append(blk[i])
	for i: int in range(ec_len):
		for ec: PackedByteArray in ec_blocks:
			out.append(ec[i])
	return out


static func _ensure_gf() -> void:
	if not _gf_exp.is_empty():
		return
	_gf_exp.resize(512)
	_gf_log.resize(256)
	var x: int = 1
	for i: int in range(255):
		_gf_exp[i] = x
		_gf_log[x] = i
		x <<= 1
		if x >= 256:
			x ^= GF_POLY
	for i: int in range(255, 512):
		_gf_exp[i] = _gf_exp[i - 255]


static func _gf_mul(a: int, b: int) -> int:
	if a == 0 or b == 0:
		return 0
	return _gf_exp[_gf_log[a] + _gf_log[b]]


static func _rs_remainder(data: PackedByteArray, ec_len: int) -> PackedByteArray:
	_ensure_gf()
	var gen: PackedInt32Array = PackedInt32Array([1])
	for i: int in range(ec_len):
		var next: PackedInt32Array = PackedInt32Array()
		next.resize(gen.size() + 1)
		var factor: int = _gf_exp[i]
		for j: int in range(gen.size()):
			next[j] ^= gen[j]
			next[j + 1] ^= _gf_mul(gen[j], factor)
		gen = next
	var rem: PackedByteArray = PackedByteArray()
	rem.resize(ec_len)
	for b: int in data:
		var lead: int = b ^ rem[0]
		for j: int in range(ec_len - 1):
			rem[j] = rem[j + 1] ^ _gf_mul(gen[j + 1], lead)
		rem[ec_len - 1] = _gf_mul(gen[ec_len], lead)
	return rem
