## Close-up ground detail (T-064) for `ground_surface.gdshader` and `road_surface.gdshader`: one
## tileable image, one ground per channel, each with mean 0.5 so the palette colour keeps its
## brightness. R soil with pebbles, G grass blades, B concrete / asphalt with grit and cracks.
extends RefCounted

const SIZE: int = 1024
const STONES: int = 2600
const BLADES: int = 30000


static func build(base_seed: int) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = base_seed
	var soil: PackedFloat32Array = _noise(base_seed + 11, 0.02, 5, 0.6)
	_add_noise(soil, _noise(base_seed + 12, 0.22, 2, 0.30))
	for _i: int in STONES:
		_stone(soil, rng, 2.0 + 9.0 * pow(rng.randf(), 3.0))
	var grass: PackedFloat32Array = _noise(base_seed + 13, 0.012, 3, 0.35)
	for i: int in BLADES:
		_blade(grass, rng, float(i) / BLADES)
	var stone: PackedFloat32Array = _noise(base_seed + 14, 0.013, 5, 0.42)
	_add_noise(stone, _noise(base_seed + 15, 0.3, 2, 0.34))
	_cracks(stone, base_seed + 16)
	_add_noise(grass, _noise(base_seed + 18, 0.022, 3, 0.62))  # tufts, still visible far away
	for ch: PackedFloat32Array in [soil, grass, stone]:
		_centre(ch)
	var img: Image = Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y: int in SIZE:
		for x: int in SIZE:
			var k: int = y * SIZE + x
			img.set_pixel(x, y, Color(soil[k], grass[k], stone[k]))
	return img


static func _noise(noise_seed: int, freq: float, octaves: int, amount: float) -> PackedFloat32Array:
	var n := FastNoiseLite.new()
	n.seed = noise_seed
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.fractal_octaves = octaves
	var bytes: PackedByteArray = n.get_seamless_image(SIZE, SIZE, false, false, 0.15).get_data()
	var out := PackedFloat32Array()
	out.resize(SIZE * SIZE)
	for i: int in out.size():
		out[i] = 0.5 + (bytes[i] / 255.0 - 0.5) * amount
	return out


static func _add_noise(ch: PackedFloat32Array, other: PackedFloat32Array) -> void:
	for i: int in ch.size():
		ch[i] += other[i] - 0.5


## A lit pebble with its small shadow on the lower right, wrapped around the tile's border.
static func _stone(ch: PackedFloat32Array, rng: RandomNumberGenerator, radius: float) -> void:
	var c := Vector2(rng.randf() * SIZE, rng.randf() * SIZE)
	var squash: float = rng.randf_range(0.65, 1.0)
	var turn: float = rng.randf() * TAU
	var tone: float = rng.randf_range(0.42, 0.78)
	var reach: int = ceili(radius * 1.6)
	for dy: int in range(-reach, reach + 1):
		for dx: int in range(-reach, reach + 1):
			var k: int = posmod(int(c.y) + dy, SIZE) * SIZE + posmod(int(c.x) + dx, SIZE)
			var p: Vector2 = Vector2(dx, dy).rotated(turn) / Vector2(radius, radius * squash)
			var d: float = p.length()
			if d < 1.0:
				var light: float = -(dx + dy) / radius * 0.16
				ch[k] = lerpf(ch[k], tone + light, smoothstep(1.0, 0.75, d))
			else:
				var s: Vector2 = Vector2(dx - radius * 0.35, dy - radius * 0.35).rotated(turn) / Vector2(radius, radius * squash)
				ch[k] -= 0.16 * smoothstep(1.15, 0.7, s.length())


## One blade: darker at the root, lighter at the tip; later blades lie on top and are lighter.
static func _blade(ch: PackedFloat32Array, rng: RandomNumberGenerator, order: float) -> void:
	var p := Vector2(rng.randf() * SIZE, rng.randf() * SIZE)
	var dir: Vector2 = Vector2.from_angle(rng.randf() * TAU)
	var bend: float = rng.randf_range(-0.035, 0.035)
	var length: int = rng.randi_range(16, 44)
	var tone: float = lerpf(0.22, 0.62, order) + rng.randf_range(-0.12, 0.16)
	for i: int in length:
		var t: float = float(i) / length
		var k: int = posmod(int(p.y), SIZE) * SIZE + posmod(int(p.x), SIZE)
		ch[k] = lerpf(ch[k], tone + 0.22 * t, 0.85)
		var side: int = posmod(int(p.y + dir.x), SIZE) * SIZE + posmod(int(p.x - dir.y), SIZE)
		ch[side] = lerpf(ch[side], tone + 0.22 * t - 0.12, 0.6 * (1.0 - t))
		p += dir
		dir = dir.rotated(bend)


static func _cracks(ch: PackedFloat32Array, noise_seed: int) -> void:
	var line: PackedFloat32Array = _noise(noise_seed, 0.006, 5, 1.0)
	var where: PackedFloat32Array = _noise(noise_seed + 1, 0.006, 2, 1.0)
	for i: int in ch.size():
		var width: float = 0.012 * smoothstep(0.48, 0.62, where[i])
		if width > 0.0:
			ch[i] -= 0.34 * smoothstep(width, width * 0.3, absf(line[i] - 0.5))


static func _centre(ch: PackedFloat32Array) -> void:
	var sum: float = 0.0
	for v: float in ch:
		sum += v
	var shift: float = 0.5 - sum / ch.size()
	for i: int in ch.size():
		ch[i] = clampf(ch[i] + shift, 0.0, 1.0)
