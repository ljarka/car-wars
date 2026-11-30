## Windowed scene capture for agents (ADR 0007, T-001). Started by `scripts/capture-scene.sh`:
##   godot --path game --rendering-method mobile --fixed-fps 60 --resolution 1280x720 \
##     res://tests/capture/capture_scene.tscn -- --scene=res://x.tscn --out=/abs/x.png --frames=N
## Instantiates the scene, waits N frames, saves the viewport PNG. Exit codes: 0 ok, 2 bad args
## or load failure, 3 single-color image, 4 save failed.
extends Node

const DEFAULT_FRAMES: int = 30
## Pixels compared on a grid; an image whose samples all match the first one is "single-color".
const GRID: int = 48
const COLOR_EPSILON: float = 0.02
const RELEASE_FRAMES: int = 3

var _scene: Node = null


func _ready() -> void:
	var scene_path: String = ""
	var out_path: String = ""
	var frames: int = DEFAULT_FRAMES
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--scene="):
			scene_path = arg.trim_prefix("--scene=")
		elif arg.begins_with("--out="):
			out_path = arg.trim_prefix("--out=")
		elif arg.begins_with("--frames="):
			frames = arg.trim_prefix("--frames=").to_int()
	if scene_path == "" or out_path == "":
		_finish(2, "usage: -- --scene=res://... --out=/abs/path.png [--frames=N]")
		return
	var packed: PackedScene = load(scene_path) as PackedScene
	if packed == null:
		_finish(2, "cannot load scene %s" % scene_path)
		return
	_scene = packed.instantiate()
	get_parent().add_child.call_deferred(_scene)
	packed = null  # a PackedScene alive at quit keeps its particle shaders past renderer teardown
	for i: int in maxi(frames, 1):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	if _is_single_color(image):
		_finish(3, "capture is a single color (%s)" % str(image.get_pixel(0, 0)))
		return
	if image.save_png(out_path) != OK:
		_finish(4, "cannot save %s" % out_path)
		return
	_finish(0, "CARWARS_CAPTURE_OK %s %dx%d" % [out_path, image.get_width(), image.get_height()])


func _is_single_color(image: Image) -> bool:
	var first: Color = image.get_pixel(0, 0)
	for gy: int in GRID:
		for gx: int in GRID:
			var x: int = gx * (image.get_width() - 1) / (GRID - 1)
			var y: int = gy * (image.get_height() - 1) / (GRID - 1)
			var c: Color = image.get_pixel(x, y)
			if absf(c.r - first.r) + absf(c.g - first.g) + absf(c.b - first.b) > COLOR_EPSILON:
				return false
	return true


func _finish(code: int, message: String) -> void:
	if code == 0:
		print(message)
	else:
		printerr("CAPTURE FAILED: ", message)
	# Free the captured scene and let a few frames pass first: audio streams stopped in
	# `_exit_tree` are only released by the audio thread's next mix (otherwise "resources still
	# in use at exit" shows up intermittently).
	if _scene != null and is_instance_valid(_scene):
		_scene.queue_free()
	for i: int in RELEASE_FRAMES:
		await get_tree().process_frame
	get_tree().quit(code)
