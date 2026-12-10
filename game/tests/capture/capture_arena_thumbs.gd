## Renders clean car-eye-level 640x360 PNG previews (no cars) for every ArenaRegistry arena.
extends Node

const SHOTS: Array = [
	{"id": ArenaRegistry.DESERT_CANYON, "pos": Vector3(-8.0, 5.5, 44.0), "look": Vector3(0.0, 2.2, -10.0)},
	{"id": ArenaRegistry.SCRAPYARD_RING, "pos": Vector3(-28.0, 7.5, 32.0), "look": Vector3(0.0, 1.2, -4.0)},
	{"id": ArenaRegistry.ROOFTOP_HELIPAD, "pos": Vector3(-26.0, 5.5, 30.0), "look": Vector3(2.0, 1.6, -4.0)},
	{"id": ArenaRegistry.PRAIRIE_FARM, "pos": Vector3(24.0, 5.0, 32.0), "look": Vector3(-6.0, 2.4, -6.0)},
	{"id": ArenaRegistry.WARSAW_BEMOWO, "pos": Vector3(-14.0, 20.0, -26.0), "look": Vector3(-22.0, 3.0, -62.0)},
	# T-034: the sandbox's own test field (its script stripped: no cars, HUD or pause menu).
	{"id": "sandbox", "pos": Vector3(-22.0, 7.0, 34.0), "look": Vector3(0.0, 1.0, -4.0)},
]
const TEST_FIELD_SCENE: String = "res://arenas/sandbox/sandbox.tscn"


func _ready() -> void:
	var out_dir: String = ProjectSettings.globalize_path("res://assets/generated/textures")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out-dir="):
			out_dir = arg.trim_prefix("--out-dir=")
	DirAccess.make_dir_recursive_absolute(out_dir)

	var cam: Camera3D = Camera3D.new()
	cam.fov = 62.0
	add_child(cam)
	cam.current = true

	for spec: Dictionary in SHOTS:
		var id: String = str(spec["id"])
		var arena: Node3D = _instantiate(id)
		add_child(arena)
		cam.look_at_from_position(spec["pos"] as Vector3, spec["look"] as Vector3, Vector3.UP)
		for _i: int in range(8):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		var out_path: String = out_dir.path_join("arena_%s.png" % id)
		var err: Error = img.save_png(out_path)
		if err != OK:
			push_error("Failed to save %s: %d" % [out_path, err])
			get_tree().quit(1)
			return
		remove_child(arena)
		arena.free()
		await get_tree().process_frame

	print("CARWARS_ARENA_THUMBS_OK count=%d" % SHOTS.size())
	get_tree().quit(0)


func _instantiate(id: String) -> Node3D:
	if id != SandboxWorld.TEST_FIELD:
		return (load(ArenaRegistry.scene_path(id)) as PackedScene).instantiate() as Node3D
	var field: Node3D = (load(TEST_FIELD_SCENE) as PackedScene).instantiate() as Node3D
	field.set_script(null)
	var pause: Node = field.get_node("Pause")
	field.remove_child(pause)
	pause.free()
	return field
