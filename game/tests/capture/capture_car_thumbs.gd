## Renders 3/4-angle garage carousel thumbnails (320x200 PNG) for every VehicleRegistry car.
## Usage: godot --path game --rendering-method mobile --resolution 320x200 --windowed
## res://tests/capture/capture_car_thumbs.tscn -- --out-dir=/abs/game/assets/generated/roster
extends Node

const THUMB_IDS: Array = [
	VehicleRegistry.PROTOTYPE,
	VehicleRegistry.CRUSHER,
	VehicleRegistry.INTERCEPTOR,
	VehicleRegistry.BRUISER,
	VehicleRegistry.VIPER,
]


func _ready() -> void:
	var out_dir: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out-dir="):
			out_dir = arg.trim_prefix("--out-dir=")
	if out_dir.is_empty():
		out_dir = ProjectSettings.globalize_path("res://assets/generated/roster")
	DirAccess.make_dir_recursive_absolute(out_dir)

	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.14, 0.09, 0.07, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.88, 0.74, 1.0)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_ACES

	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.92, 0.78, 1.0)
	sun.light_energy = 1.5
	sun.look_at_from_position(Vector3(5.0, 7.0, 6.0), Vector3.ZERO, Vector3.UP)
	add_child(sun)

	var rim: DirectionalLight3D = DirectionalLight3D.new()
	rim.light_color = Color(1.0, 0.66, 0.32, 1.0)
	rim.light_energy = 0.7
	rim.look_at_from_position(Vector3(-5.0, 4.0, -5.0), Vector3.ZERO, Vector3.UP)
	add_child(rim)

	var cam: Camera3D = Camera3D.new()
	cam.fov = 32.0
	cam.look_at_from_position(Vector3(2.55, 1.85, 3.75), Vector3(0.0, 0.72, 0.0), Vector3.UP)
	add_child(cam)
	cam.current = true

	var mount: Node3D = Node3D.new()
	add_child(mount)

	for id: String in THUMB_IDS:
		var car: ChassisPhysics = VehicleRegistry.instantiate(id, 0)
		car.freeze = true
		car.set_physics_process(false)
		car.set_process(false)
		mount.add_child(car)
		var visual: Node = car.get_node_or_null("Visual")
		var ride_h: float = float(visual.call("ride_height")) if (visual != null and visual.has_method("ride_height")) else 0.55
		car.position = Vector3(0.0, ride_h + 0.12, 0.0)
		car.rotation = Vector3(0.0, PI - 0.18, 0.0)
		for _i: int in range(6):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		var out_path: String = out_dir.path_join("thumb_%s.png" % id)
		var err: Error = img.save_png(out_path)
		if err != OK:
			push_error("Failed to save %s: %d" % [out_path, err])
			get_tree().quit(1)
			return
		mount.remove_child(car)
		car.free()
		await get_tree().process_frame

	print("CARWARS_THUMBS_OK count=%d" % THUMB_IDS.size())
	get_tree().quit(0)
