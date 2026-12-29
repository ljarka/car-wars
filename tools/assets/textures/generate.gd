## Deterministic texture generator (T-007c, ADR 0016 item 6). Run through
## `./scripts/build-assets.sh textures` (pinned Godot, headless):
##   godot --headless --path game -s <this file> -- <out_dir>
## Writes: surface_noise.png (tileable detail for world_surface.gdshader), ground_detail.png
## (T-064: R soil with pebbles, G grass blades, B cracked concrete; tileable), smoke/fire flipbooks
## (4x4 frames), flash.png, scorch.png, skid.png, blob_shadow.png, UI slider grabber + toggle
## icons. Fixed seeds -> identical bytes.
extends SceneTree

const GroundDetail: GDScript = preload("ground_detail.gd")

const SEED: int = 7031
const FRAMES: int = 4  # flipbook grid FRAMES x FRAMES
const CELL: int = 128
const ACCENT: Color = Color(1.0, 0.62, 0.12)
const TOGGLE_W: int = 104
const TOGGLE_H: int = 56


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("usage: -- <out_dir>")
		quit(2)
		return
	var out: String = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	_save(_surface_noise(), out, "surface_noise.png")
	_save(GroundDetail.build(SEED), out, "ground_detail.png")
	_save(_flipbook(false), out, "smoke_flipbook.png")
	_save(_flipbook(true), out, "fire_flipbook.png")
	_save(_radial(128, 2.2, Color(1, 0.95, 0.8), false), out, "flash.png")
	_save(_scorch(), out, "scorch.png")
	_save(_skid(), out, "skid.png")
	_save(_radial(128, 1.6, Color(0, 0, 0), false), out, "blob_shadow.png")
	_save(_knob(56, ACCENT, Color(1, 1, 1)), out, "ui_slider_grabber.png")
	_save(_toggle(true), out, "ui_toggle_on.png")
	_save(_toggle(false), out, "ui_toggle_off.png")
	quit(0)


func _save(img: Image, dir: String, name: String) -> void:
	var path: String = dir.path_join(name)
	if img.save_png(path) != OK:
		push_error("cannot save " + path)
	else:
		print("generated ", path)


func _noise(seed_offset: int, freq: float, octaves: int) -> FastNoiseLite:
	var n: FastNoiseLite = FastNoiseLite.new()
	n.seed = SEED + seed_offset
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = octaves
	return n


## Grey, tileable, mid-contrast detail (shader multiplies palette colours with it).
func _surface_noise() -> Image:
	var size: int = 512
	var coarse: Image = _noise(1, 0.012, 4).get_seamless_image(size, size, false, false, 0.15)
	var fine: Image = _noise(2, 0.08, 2).get_seamless_image(size, size, false, false, 0.15)
	var img: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y: int in size:
		for x: int in size:
			var v: float = 0.55 + 0.35 * (coarse.get_pixel(x, y).r - 0.5) + 0.2 * (fine.get_pixel(x, y).r - 0.5)
			v = clampf(v, 0.0, 1.0)
			img.set_pixel(x, y, Color(v, v, v, 1.0))
	return img


## 16-frame puff: grows, softens and fades; fire variant is hot in the middle and cools to smoke.
func _flipbook(fire: bool) -> Image:
	var size: int = CELL * FRAMES
	var img: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	var n: FastNoiseLite = _noise(3 if fire else 4, 0.022, 3)
	var total: int = FRAMES * FRAMES
	for f: int in total:
		var t: float = float(f) / float(total - 1)
		var ox: int = (f % FRAMES) * CELL
		var oy: int = (f / FRAMES) * CELL
		var radius: float = lerpf(0.42, 0.95, t)
		for y: int in CELL:
			for x: int in CELL:
				var u: float = (x - CELL * 0.5) / (CELL * 0.5)
				var v: float = (y - CELL * 0.5) / (CELL * 0.5)
				var d: float = sqrt(u * u + v * v)
				var wobble: float = n.get_noise_3d(x * 1.0, y * 1.0, f * 6.0) * 0.28
				var a: float = smoothstep(0.0, 0.55, 1.0 - (d + wobble) / radius)
				a *= 1.0 - t * (0.7 if not fire else 0.55)
				var c: Color
				if fire:
					var heat: float = clampf((1.0 - d / radius) * (1.0 - t) * 1.6, 0.0, 1.0)
					c = Color(1.0, 0.25, 0.05).lerp(Color(1.0, 0.9, 0.45), heat)
					c = c.lerp(Color(0.25, 0.22, 0.2), clampf(t * 1.3 - 0.35, 0.0, 1.0))
				else:
					var shade: float = 0.82 + 0.18 * n.get_noise_3d(y * 1.0, x * 1.0, f * 5.0)
					c = Color(shade, shade, shade)
				img.set_pixel(ox + x, oy + y, Color(c.r, c.g, c.b, a))
	return img


func _radial(size: int, falloff: float, color: Color, star: bool) -> Image:
	var img: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y: int in size:
		for x: int in size:
			var u: float = (x + 0.5) / size * 2.0 - 1.0
			var v: float = (y + 0.5) / size * 2.0 - 1.0
			var d: float = sqrt(u * u + v * v)
			var a: float = pow(clampf(1.0 - d, 0.0, 1.0), falloff)
			if star:
				var rays: float = pow(absf(cos(atan2(v, u) * 4.0)), 12.0) * clampf(1.0 - d, 0.0, 1.0)
				a = clampf(a + rays * 0.6, 0.0, 1.0)
			img.set_pixel(x, y, Color(color.r, color.g, color.b, a))
	return img


func _scorch() -> Image:
	var size: int = 256
	var img: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	var n: FastNoiseLite = _noise(5, 0.03, 4)
	for y: int in size:
		for x: int in size:
			var u: float = (x + 0.5) / size * 2.0 - 1.0
			var v: float = (y + 0.5) / size * 2.0 - 1.0
			var d: float = sqrt(u * u + v * v) + n.get_noise_2d(x, y) * 0.35
			var a: float = clampf(1.0 - d, 0.0, 1.0)
			a = clampf(a * 1.6, 0.0, 0.92)
			img.set_pixel(x, y, Color(0.05, 0.04, 0.035, a))
	return img


## Anti-aliased disc with a ring (slider grabber), thumb-sized.
func _knob(size: int, fill: Color, ring: Color) -> Image:
	var img: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	var r: float = size * 0.5 - 1.0
	for y: int in size:
		for x: int in size:
			var d: float = Vector2(x + 0.5 - size * 0.5, y + 0.5 - size * 0.5).length()
			var a: float = clampf(r - d, 0.0, 1.0)
			var c: Color = ring if d > r - 4.0 else fill
			img.set_pixel(x, y, Color(c.r, c.g, c.b, a))
	return img


## Pill switch: track + knob (on = accent, knob right; off = slate, knob left).
func _toggle(on: bool) -> Image:
	var img: Image = Image.create(TOGGLE_W, TOGGLE_H, false, Image.FORMAT_RGBA8)
	var track: Color = ACCENT if on else Color(0.3, 0.33, 0.4)
	var h: float = TOGGLE_H * 0.5
	var knob_x: float = TOGGLE_W - h if on else h
	for y: int in TOGGLE_H:
		for x: int in TOGGLE_W:
			var px: Vector2 = Vector2(x + 0.5, y + 0.5)
			var cx: float = clampf(px.x, h, TOGGLE_W - h)
			var a: float = clampf(h - 1.0 - px.distance_to(Vector2(cx, h)), 0.0, 1.0)
			var c: Color = track
			if px.distance_to(Vector2(knob_x, h)) < h - 6.0:
				c = Color(0.97, 0.97, 0.97)
			img.set_pixel(x, y, Color(c.r, c.g, c.b, a))
	return img


## Tyre tread strip, tiles along V.
func _skid() -> Image:
	var w: int = 64
	var h: int = 128
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var n: FastNoiseLite = _noise(6, 0.1, 2)
	for y: int in h:
		for x: int in w:
			var edge: float = clampf(1.0 - absf((x + 0.5) / w * 2.0 - 1.0), 0.0, 1.0)
			var tread: float = 0.7 + 0.3 * sin(y * TAU / 16.0) * (1.0 if (x / 8) % 2 == 0 else -1.0)
			var a: float = clampf(pow(edge, 0.6) * tread * (0.8 + 0.2 * n.get_noise_2d(x, y)), 0.0, 1.0)
			img.set_pixel(x, y, Color(0.06, 0.06, 0.06, a * 0.85))
	return img
