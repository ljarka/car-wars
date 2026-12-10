## Drawing surface + primitives for the skyline panoramas (T-038). Extended by the painters.
extends RefCounted

const W: int = 4096
const H: int = 512
const SEED: int = 38038
const FAR: Color = Color(0.60, 0.66, 0.76)
const MID: Color = Color(0.47, 0.52, 0.60)
const GLASS: Color = Color(0.46, 0.58, 0.74)
const TREE: Color = Color(0.24, 0.34, 0.21)
const GROUND: Color = Color(0.46, 0.52, 0.38)

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _img: Image


## Starts a fresh transparent panorama with a deterministic seed.
func begin(seed: int) -> void:
	_rng.seed = seed
	_img = Image.create(W, H, false, Image.FORMAT_RGBA8)
	_img.fill(Color(0, 0, 0, 0))


func image() -> Image:
	return _img

func _px(x: int, y: int, c: Color) -> void:
	if y < 0 or y >= H:
		return
	_img.set_pixel(posmod(x, W), y, c)


func _rect(x: int, top: int, w: int, h: int, c: Color) -> void:
	for yy: int in range(top, top + h):
		for xx: int in range(x, x + w):
			_px(xx, yy, c)


## A building block with a faint window grid (low contrast: it is far away).
func _ground_band(ground: Color) -> void:
	for yy: int in range(H - 10, H):
		var t: float = float(yy - (H - 10)) / 10.0
		for xx: int in W:
			var c: Color = _img.get_pixel(xx, yy)
			var base: Color = c if c.a > 0.0 else ground
			_img.set_pixel(xx, yy, base.lerp(ground, t))


# --- shared helpers for the landscape panoramas -------------------------------------------

## Seamless 1D height profile (pixels) from noise sampled on a circle.
func _profile(seed_off: int, freq: float, lo: float, hi: float, octaves: int = 4) -> PackedFloat32Array:
	var n := FastNoiseLite.new()
	n.seed = SEED + seed_off
	n.frequency = freq
	n.fractal_octaves = octaves
	var out := PackedFloat32Array()
	out.resize(W)
	for x: int in W:
		var a: float = float(x) / float(W) * TAU
		var v: float = n.get_noise_2d(cos(a) * 100.0, sin(a) * 100.0) * 0.5 + 0.5
		out[x] = lerpf(lo, hi, clampf(v, 0.0, 1.0))
	return out


## Fills each column from `H - h[x]` down to the ground; `strata` > 0 adds darker bands.
func _fill_profile(h: PackedFloat32Array, c: Color, strata: int = 0) -> void:
	for x: int in W:
		var top: int = H - int(h[x])
		for yy: int in range(maxi(top, 0), H):
			var col: Color = c
			if strata > 0 and ((yy / strata) % 3) == 0:
				col = c.darkened(0.07)
			# Lit from above: the crest is a touch lighter.
			if yy - top < 2:
				col = c.lightened(0.06)
			_px(x, yy, col)


func _blob(cx: int, cy: int, r: int, c: Color) -> void:
	for yy: int in range(cy - r, cy + r + 1):
		for xx: int in range(cx - r, cx + r + 1):
			if (xx - cx) * (xx - cx) + (yy - cy) * (yy - cy) <= r * r:
				_px(xx, yy, c)


func _soft_blob(cx: int, cy: int, r: int, c: Color) -> void:
	for yy: int in range(cy - r, cy + r + 1):
		for xx: int in range(cx - r, cx + r + 1):
			var d: float = sqrt(float((xx - cx) * (xx - cx) + (yy - cy) * (yy - cy))) / float(r)
			if d <= 1.0 and yy >= 0 and yy < H:
				var px: int = posmod(xx, W)
				var under: Color = _img.get_pixel(px, yy)
				var a: float = c.a * (1.0 - d * d)
				var out: Color = under.lerp(Color(c.r, c.g, c.b, 1.0), a) if under.a > 0.0 else Color(c.r, c.g, c.b, maxf(under.a, a))
				_img.set_pixel(px, yy, out)


func _line(x0: int, y0: int, x1: int, y1: int, c: Color) -> void:
	var steps: int = maxi(absi(x1 - x0), absi(y1 - y0))
	for i: int in steps + 1:
		var t: float = float(i) / float(maxi(steps, 1))
		_px(roundi(lerpf(x0, x1, t)), roundi(lerpf(y0, y1, t)), c)


