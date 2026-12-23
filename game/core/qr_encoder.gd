## Pure GDScript QR Code encoder (ISO/IEC 18004, Byte mode, ECC M, Versions 1–14, up to 362 bytes).
## Builds the module matrix, selects the optimal mask (lowest standard penalty N1–N4), writes BCH
## format/version bits, and renders a crisp black-on-white `Image` with a standard 4-module quiet zone.
## Public: `QUIET_ZONE`, `encode(text) -> Dictionary` (`{size, version, modules}` or `{}` on error),
## `to_image(text, module_px, quiet_modules) -> Image`.
class_name QrEncoder
extends RefCounted

const QUIET_ZONE: int = 4
const FORMAT_MASK: int = 0x5412
const FORMAT_POLY: int = 0x537
const VERSION_POLY: int = 0x1F25


## Encodes `text` (UTF-8) into `{size: int, version: int, modules: PackedByteArray}` where
## `modules[r * size + c]` is 1 (dark) or 0 (light). Returns `{}` when empty or > 362 bytes.
static func encode(text: String) -> Dictionary:
	var payload: PackedByteArray = text.to_utf8_buffer()
	var version: int = QrReedSolomon.pick_version(payload.size())
	if version == 0:
		return {}
	var size: int = 17 + version * 4
	var codewords: PackedByteArray = QrReedSolomon.encode_codewords(payload, version)
	var base: PackedByteArray = PackedByteArray()
	var is_func: PackedByteArray = PackedByteArray()
	base.resize(size * size)
	is_func.resize(size * size)
	_place_function_patterns(base, is_func, size, version)
	_place_data_bits(base, is_func, size, codewords)
	var best_mask: int = 0
	var best_penalty: int = 1 << 30
	var best_grid: PackedByteArray = PackedByteArray()
	for mask: int in range(8):
		var grid: PackedByteArray = _apply_mask(base, is_func, size, mask)
		_write_format_bits(grid, size, mask)
		if version >= 7:
			_write_version_bits(grid, size, version)
		var pen: int = _penalty(grid, size)
		if pen < best_penalty:
			best_penalty = pen
			best_mask = mask
			best_grid = grid
	return {"size": size, "version": version, "mask": best_mask, "modules": best_grid}


static func to_image(text: String, module_px: int = 8, quiet_modules: int = QUIET_ZONE) -> Image:
	var qr: Dictionary = encode(text)
	if qr.is_empty():
		return null
	var n: int = int(qr["size"])
	var modules: PackedByteArray = qr["modules"] as PackedByteArray
	var total_mod: int = n + quiet_modules * 2
	var px: int = maxi(1, module_px)
	var img_size: int = total_mod * px
	var img: Image = Image.create_empty(img_size, img_size, false, Image.FORMAT_RGB8)
	img.fill(Color.WHITE)
	for r: int in range(n):
		for c: int in range(n):
			if modules[r * n + c] != 0:
				var rect: Rect2i = Rect2i((c + quiet_modules) * px, (r + quiet_modules) * px, px, px)
				img.fill_rect(rect, Color.BLACK)
	return img


static func _set_func(grid: PackedByteArray, is_func: PackedByteArray, size: int,
		r: int, c: int, dark: bool) -> void:
	var idx: int = r * size + c
	grid[idx] = 1 if dark else 0
	is_func[idx] = 1


static func _place_function_patterns(grid: PackedByteArray, is_func: PackedByteArray,
		size: int, version: int) -> void:
	_place_finder(grid, is_func, size, 0, 0)
	_place_finder(grid, is_func, size, 0, size - 7)
	_place_finder(grid, is_func, size, size - 7, 0)
	for i: int in range(8, size - 8):
		_set_func(grid, is_func, size, 6, i, (i % 2) == 0)
		_set_func(grid, is_func, size, i, 6, (i % 2) == 0)
	var coords: Array = QrReedSolomon.version_info(version)[6] as Array
	var n_coords: int = coords.size()
	for yi: int in range(n_coords):
		for xi: int in range(n_coords):
			var on_finder: bool = (yi == 0 and xi == 0) \
				or (yi == 0 and xi == n_coords - 1) \
				or (yi == n_coords - 1 and xi == 0)
			if not on_finder:
				_place_alignment(grid, is_func, size, int(coords[yi]), int(coords[xi]))
	_set_func(grid, is_func, size, size - 8, 8, true)  # dark module
	# Reserve format info areas so data placement skips them.
	for i: int in range(9):
		if i != 6:
			_set_func(grid, is_func, size, 8, i, false)
			_set_func(grid, is_func, size, i, 8, false)
	for i: int in range(8):
		_set_func(grid, is_func, size, 8, size - 1 - i, false)
		if i < 7:
			_set_func(grid, is_func, size, size - 1 - i, 8, false)
	if version >= 7:
		for r: int in range(6):
			for k: int in range(3):
				_set_func(grid, is_func, size, r, size - 11 + k, false)
				_set_func(grid, is_func, size, size - 11 + k, r, false)


static func _place_finder(grid: PackedByteArray, is_func: PackedByteArray,
		size: int, top: int, left: int) -> void:
	for dr: int in range(-1, 8):
		var r: int = top + dr
		if r < 0 or r >= size:
			continue
		for dc: int in range(-1, 8):
			var c: int = left + dc
			if c < 0 or c >= size:
				continue
			var border: bool = dr == -1 or dr == 7 or dc == -1 or dc == 7
			var outer: bool = dr == 0 or dr == 6 or dc == 0 or dc == 6
			var center: bool = dr >= 2 and dr <= 4 and dc >= 2 and dc <= 4
			_set_func(grid, is_func, size, r, c, (not border) and (outer or center))


static func _place_alignment(grid: PackedByteArray, is_func: PackedByteArray,
		size: int, cy: int, cx: int) -> void:
	for dr: int in range(-2, 3):
		for dc: int in range(-2, 3):
			var d: int = maxi(absi(dr), absi(dc))
			_set_func(grid, is_func, size, cy + dr, cx + dc, d != 1)


static func _place_data_bits(grid: PackedByteArray, is_func: PackedByteArray,
		size: int, codewords: PackedByteArray) -> void:
	var total_bits: int = codewords.size() * 8
	var bit_idx: int = 0
	var upward: bool = true
	var col: int = size - 1
	while col > 0:
		if col == 6:
			col -= 1
		for step: int in range(size):
			var r: int = (size - 1 - step) if upward else step
			for dx: int in range(2):
				var c: int = col - dx
				var idx: int = r * size + c
				if is_func[idx] != 0:
					continue
				var bit: int = 0
				if bit_idx < total_bits:
					bit = (codewords[bit_idx >> 3] >> (7 - (bit_idx & 7))) & 1
					bit_idx += 1
				grid[idx] = bit
		upward = not upward
		col -= 2


static func _apply_mask(base: PackedByteArray, is_func: PackedByteArray,
		size: int, mask: int) -> PackedByteArray:
	var out: PackedByteArray = base.duplicate()
	for r: int in range(size):
		for c: int in range(size):
			var idx: int = r * size + c
			if is_func[idx] == 0 and _mask_bit(mask, r, c):
				out[idx] = 1 - out[idx]
	return out


static func _mask_bit(mask: int, r: int, c: int) -> bool:
	match mask:
		0: return (r + c) % 2 == 0
		1: return r % 2 == 0
		2: return c % 3 == 0
		3: return (r + c) % 3 == 0
		4: return ((r / 2) + (c / 3)) % 2 == 0
		5: return ((r * c) % 2) + ((r * c) % 3) == 0
		6: return (((r * c) % 2) + ((r * c) % 3)) % 2 == 0
		7: return (((r + c) % 2) + ((r * c) % 3)) % 2 == 0
	return false


static func _write_format_bits(grid: PackedByteArray, size: int, mask: int) -> void:
	# ECC Level M = 0b00, so 5-bit format data = mask.
	var data: int = mask & 7
	var rem: int = data << 10
	for i: int in range(4, -1, -1):
		if ((rem >> (i + 10)) & 1) != 0:
			rem ^= FORMAT_POLY << i
	var bits: int = ((data << 10) | rem) ^ FORMAT_MASK
	for i: int in range(6):
		grid[8 * size + i] = (bits >> (14 - i)) & 1
	grid[8 * size + 7] = (bits >> 8) & 1
	grid[8 * size + 8] = (bits >> 7) & 1
	grid[7 * size + 8] = (bits >> 6) & 1
	for i: int in range(6):
		grid[(5 - i) * size + 8] = (bits >> (5 - i)) & 1
	for i: int in range(7):
		grid[(size - 1 - i) * size + 8] = (bits >> (14 - i)) & 1
	for i: int in range(8):
		grid[8 * size + (size - 8 + i)] = (bits >> (7 - i)) & 1


static func _write_version_bits(grid: PackedByteArray, size: int, version: int) -> void:
	var rem: int = version << 12
	for i: int in range(5, -1, -1):
		if ((rem >> (i + 12)) & 1) != 0:
			rem ^= VERSION_POLY << i
	var bits: int = (version << 12) | rem
	for i: int in range(18):
		var b: int = (bits >> i) & 1
		var a: int = size - 11 + (i % 3)
		var d: int = i / 3
		grid[d * size + a] = b
		grid[a * size + d] = b


static func _penalty(grid: PackedByteArray, size: int) -> int:
	var score: int = 0
	var dark: int = 0
	for r: int in range(size):
		var row_run: int = 1
		var col_run: int = 1
		dark += grid[r * size]
		for c: int in range(1, size):
			var rv: int = grid[r * size + c]
			dark += rv
			if rv == grid[r * size + c - 1]:
				row_run += 1
				if row_run == 5:
					score += 3
				elif row_run > 5:
					score += 1
			else:
				row_run = 1
			if grid[c * size + r] == grid[(c - 1) * size + r]:
				col_run += 1
				if col_run == 5:
					score += 3
				elif col_run > 5:
					score += 1
			else:
				col_run = 1
	for r: int in range(size - 1):
		for c: int in range(size - 1):
			var v: int = grid[r * size + c]
			if v == grid[r * size + c + 1] and v == grid[(r + 1) * size + c] \
					and v == grid[(r + 1) * size + c + 1]:
				score += 3
	var pct: int = (dark * 100) / (size * size)
	score += (absi(pct - 50) / 5) * 10
	return score
