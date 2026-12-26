## Capture scene (T-060): Paradise Island — `wide`, `air`, `spawn` (chase camera at the start), `lagoon`
## (wading along the beach), `falls`, `pool` (its foot), `sea` (open sea from a jump), `top` (view from the hill), `arch`, `wreck`, `beach`,
## `graph` (bot waypoints from above). Pick with the `CARWARS_SHOT` environment variable;
## a comma list renders each shot into `CARWARS_SHOT_DIR` in one run and quits.
extends Node3D

const SHOTS: Dictionary = {
	"wide": [Vector3(70.0, 34.0, 88.0), Vector3(0.0, 0.0, 0.0), 58.0],
	"air": [Vector3(-150.0, 95.0, 150.0), Vector3(0.0, 0.0, 0.0), 55.0],
	"falls": [Vector3(4.0, 2.4, 30.0), Vector3(-0.5, 2.3, 8.0), 60.0],
	"pool": [Vector3(5.5, 2.6, 21.5), Vector3(-0.8, 1.0, 11.0), 60.0],
	"sea": [Vector3(10.0, 9.0, 60.0), Vector3(60.0, 0.0, 160.0), 65.0],
	"top": [Vector3(3.0, 8.4, 6.0), Vector3(26.0, 4.0, -50.0), 65.0],
	"arch": [Vector3(36.5, 2.6, 19.0), Vector3(48.0, 3.0, 28.0), 62.0],
	"wreck": [Vector3(33.0, 3.4, 79.0), Vector3(29.0, 2.4, 57.0), 62.0],
	"beach": [Vector3(60.0, 1.7, -14.0), Vector3(90.0, 0.4, -60.0), 62.0],
	"graph": [Vector3(0.0, 165.0, 0.1), Vector3.ZERO, 58.0],
}

var _rig: CombatRig = null
var _cars: Array[ChassisPhysics] = []


func _ready() -> void:
	var names: PackedStringArray = OS.get_environment("CARWARS_SHOT").split(",", false)
	var first: String = names[0] if not names.is_empty() else "wide"
	var arena: ParadiseIsland = (load(ArenaRegistry.scene_path(ArenaRegistry.PARADISE_ISLAND)) as PackedScene).instantiate() as ParadiseIsland
	arena.show_waypoints = first == "graph"
	add_child(arena)
	var spawns: Array[Transform3D] = ArenaBuilder.spawn_points(arena.layout)
	for slot: int in 2:
		var car: ChassisPhysics = VehicleRegistry.instantiate(["bruiser", "viper"][slot], slot)
		car.transform = spawns[slot]
		add_child(car)
		_cars.append(car)
	_rig = CombatRig.new()
	add_child(_rig)
	_rig.setup(_cars, [BoostMeter.new(Tuning.config), BoostMeter.new(Tuning.config)],
			ArenaBuilder.pad_specs(arena.layout), 5, null, ArenaBuilder.prop_specs(arena.layout))
	if names.size() < 2:
		_shot(first)
	else:
		_batch(names)


func _shot(mode: String) -> void:
	for cam: Node in get_children():
		if cam is Camera3D or cam is ChaseCamera:
			cam.free()
	if SHOTS.has(mode):
		var cam := Camera3D.new()
		cam.fov = float(SHOTS[mode][2])
		cam.far = ChaseCamera.CAMERA_FAR_M
		add_child(cam)
		cam.look_at_from_position(SHOTS[mode][0] as Vector3, SHOTS[mode][1] as Vector3)
		cam.current = true
		return
	if mode == "lagoon":
		_cars[0].queue_correction(CarState.from_transform(Transform3D(Basis(Vector3.UP, deg_to_rad(-150.0)),
				Vector3(58.0, 0.2, -47.0)), Vector3(5.0, 0.0, 9.0), Vector3.ZERO), 1.0)
	var chase := ChaseCamera.new()
	chase.target = _cars[0]
	add_child(chase)
	chase.snap()
	chase.camera.current = true
	var inp := PlayerInput.new()
	inp.throttle = 1.0 if mode == "lagoon" else 0.0
	_cars[0].set_input(inp)


func _batch(names: PackedStringArray) -> void:
	RenderingServer.render_loop_enabled = false
	for mode: String in names:
		_shot(mode)
		for _i: int in 40:
			await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
		for _i: int in 2:
			await RenderingServer.frame_post_draw
		RenderingServer.render_loop_enabled = false
		get_viewport().get_texture().get_image().save_png(OS.get_environment("CARWARS_SHOT_DIR").path_join(mode + ".png"))
		print("shot ", mode)
	get_tree().quit()


func _exit_tree() -> void:
	if _rig != null:
		_rig.teardown()
