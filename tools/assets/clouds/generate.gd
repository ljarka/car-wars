## Deterministic cloud-layer generator (T-040, own work, CC0). Run through
## `./scripts/build-assets.sh clouds` (pinned Godot, headless):
##   godot --headless --path game -s <this file> -- <out_dir>
## Writes one tileable 1024 x 1024 texture per sky style, read by `look_sky.gdshader` through
## `LookPalette.clouds`: R = cloud opacity, G = light (0 = shaded underside, 1 = sunlit top),
## B = soft edge glow (thin fringes, lit when looking toward the sun). Styles:
## `cumulus` (Warsaw: separate fair-weather puffs), `fair` (farm: smaller, scattered),
## `wisps` (desert: thin streaks, mostly clear), `overcast` (scrapyard: a broken grey deck),
## `dusk` (rooftop: long low banks for a sunset).
extends SceneTree

const SIZE: int = 1024
const SEED: int = 40040
## name: [frequency, octaves, cover (density threshold), softness, warp, light offset px, gain]
const STYLES: Dictionary = {
	"cumulus": [3.0, 5, 0.53, 0.16, 18.0, 14.0, 4.0],
	"fair": [5.0, 5, 0.60, 0.14, 12.0, 10.0, 3.0],
	"wisps": [2.0, 4, 0.62, 0.22, 40.0, 8.0, 1.6],
	"overcast": [2.0, 6, 0.40, 0.30, 24.0, 18.0, 2.4],
	"dusk": [2.5, 5, 0.54, 0.20, 30.0, 12.0, 2.6],
}


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("usage: -- <out_dir>")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(args[0])
	var ok: bool = true
	var i: int = 0
	for name: String in STYLES:
		var path: String = args[0].path_join(name + "_clouds.png")
		if _paint(STYLES[name] as Array, SEED + i * 101).save_png(path) != OK:
			push_error("cannot write " + path)
			ok = false
		else:
			print("generated " + path)
		i += 1
	quit(0 if ok else 1)


## Seamless fractal noise as a flat float array (row-major, SIZE x SIZE, 0..1).
func _field(freq: float, octaves: int, seed: int, warp: float) -> PackedFloat32Array:
	var n: FastNoiseLite = FastNoiseLite.new()
	n.seed = seed
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq / float(SIZE)
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = octaves
	n.fractal_gain = 0.5
	if warp > 0.0:
		n.domain_warp_enabled = true
		n.domain_warp_type = FastNoiseLite.DOMAIN_WARP_SIMPLEX
		n.domain_warp_amplitude = warp
		n.domain_warp_frequency = freq * 1.5 / float(SIZE)
	var img: Image = n.get_seamless_image(SIZE, SIZE, false, false, 0.1, true)
	img.convert(Image.FORMAT_RF)
	var out: PackedFloat32Array = img.get_data().to_float32_array()
	return out


func _at(f: PackedFloat32Array, x: int, y: int) -> float:
	return f[posmod(y, SIZE) * SIZE + posmod(x, SIZE)]


func _paint(s: Array, seed: int) -> Image:
	var freq: float = s[0]
	var cover: float = s[2]
	var soft: float = s[3]
	var off: int = int(s[5])
	var gain: float = s[6]
	var base: PackedFloat32Array = _field(freq, int(s[1]), seed, float(s[4]))
	# Low-frequency patchiness: some sky stays clear, some is crowded.
	var patch: PackedFloat32Array = _field(maxf(1.0, freq * 0.35), 2, seed + 7, 0.0)
	var dens: PackedFloat32Array = PackedFloat32Array()
	dens.resize(SIZE * SIZE)
	for k: int in SIZE * SIZE:
		var v: float = base[k] + (patch[k] - 0.5) * 0.35
		dens[k] = smoothstep(cover, cover + soft, v)
	var img: Image = Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y: int in SIZE:
		for x: int in SIZE:
			var d: float = dens[y * SIZE + x]
			# Denser toward the light (fixed +x+y) = this point sits in its shadow.
			var ahead: float = _at(dens, x + off, y + off)
			var light: float = clampf(1.0 - maxf(0.0, ahead - d) * gain, 0.0, 1.0)
			light = clampf(light * lerpf(1.0, 0.72, d * d) + 0.08, 0.0, 1.0)
			var edge: float = clampf(d * (1.0 - d) * 4.0, 0.0, 1.0)
			img.set_pixel(x, y, Color(d, light, edge, 1.0))
	return img
