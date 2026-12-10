## Deterministic horizon skyline generator (T-038, own work, CC0). Run through
## `./scripts/build-assets.sh skyline` (pinned Godot, headless):
##   godot --headless --path game -s <this file> -- <out_dir>
## Writes one 4096 x 512 RGBA panorama per arena (wraps horizontally, 360 degrees once), read by
## `look_sky.gdshader` through `LookPalette.skyline`: `farm_`, `desert_`, `scrapyard_`,
## `rooftop_` and `warsaw_skyline.png`. Warsaw: hazy far city with a
## Palace-of-Culture-like stepped tower and glass skyscrapers (one cluster, plus a smaller one on
## the far side), nearer panel blocks, a tree line, and a soft ground band. Painters: `_canvas.gd` <- `_city.gd` <- `_land.gd`.
extends SceneTree

const PAINTERS: String = "_land.gd"
const SEED: int = 38038


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("usage: -- <out_dir>")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(args[0])
	var painter: RefCounted = load((get_script() as Script).resource_path.get_base_dir().path_join(PAINTERS)).new()
	var ok: bool = true
	for name: String in ["warsaw", "farm", "desert", "scrapyard", "rooftop"]:
		painter.call("begin", SEED if name == "warsaw" else SEED + name.hash() % 1000)
		painter.call("_paint_" + name)
		var path: String = args[0].path_join(name + "_skyline.png")
		if (painter.call("image") as Image).save_png(path) != OK:
			push_error("cannot write " + path)
			ok = false
		else:
			print("generated " + path)
	quit(0 if ok else 1)
