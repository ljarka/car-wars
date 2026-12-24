## Capture scene (T-057): Frost Pass — `wide` (overview), `spawn` (chase camera at the start),
## `lake` (sliding over the ice), `bridge` (view along the track),
## `train`, `train_side`, `train_enter`, `train_top`, `train_warning`, `train_lamps` (T-058), `graph` (bot waypoints from above).
## Pick one with the `CARWARS_SHOT` environment variable.
extends Node3D

var _rig: CombatRig = null


func _ready() -> void:
	var mode: String = OS.get_environment("CARWARS_SHOT")
	var arena: FrostPass = (load(ArenaRegistry.scene_path(ArenaRegistry.FROST_PASS)) as PackedScene).instantiate() as FrostPass
	arena.show_waypoints = mode == "graph"
	add_child(arena)
	var spawns: Array[Transform3D] = ArenaBuilder.spawn_points(arena.layout)
	var cars: Array[ChassisPhysics] = []
	for slot: int in 2:
		var car: ChassisPhysics = VehicleRegistry.instantiate(["bruiser", "viper"][slot], slot)
		car.transform = spawns[slot]
		add_child(car)
		cars.append(car)
	_rig = CombatRig.new()
	add_child(_rig)
	_rig.setup(cars, [BoostMeter.new(Tuning.config), BoostMeter.new(Tuning.config)],
			ArenaBuilder.pad_specs(arena.layout), 5, null, ArenaBuilder.prop_specs(arena.layout))
	match mode:
		"spawn", "lake":
			if mode == "lake":
				cars[0].position = Vector3(9.0, 1.0, 24.0)
				cars[0].rotation_degrees.y = 25.0
			var chase := ChaseCamera.new()
			chase.target = cars[0]
			add_child(chase)
			chase.snap()
			chase.camera.current = true
			var inp := PlayerInput.new()
			inp.throttle = 1.0
			inp.steer = -0.6 if mode == "lake" else 0.0
			cars[0].set_input(inp)
		"train", "train_side", "train_enter", "train_top", "train_warning", "train_lamps":
			_train_shot(arena, mode, cars)
		"bridge":
			_camera(Vector3(24.0, 4.0, 9.0), Vector3(60.0, 3.5, -1.0), 60.0)
		"graph":
			_camera(Vector3(0.0, 175.0, 0.1), Vector3.ZERO, 55.0)
		_:
			_camera(Vector3(66.0, 40.0, 84.0), Vector3(0.0, 1.0, 0.0), 55.0)


## `CARWARS_TRAIN_X`: where the nose is in the first frame (default 6).
func _train_shot(arena: FrostPass, mode: String, cars: Array[ChassisPhysics]) -> void:
	arena.setup_hazards(cars, _rig.hulls, [])
	var x: String = OS.get_environment("CARWARS_TRAIN_X")
	var s: TrainSchedule = arena.train.schedule.at(0.0)
	arena.train.clock_offset_s = s.eta_s(float(x) if x != "" else 6.0)
	match mode:
		"train":
			_camera(Vector3(27.0, 3.2, 12.0), Vector3(4.0, 2.2, 0.0), 55.0)
		"train_side":
			_camera(Vector3(-2.0, 2.4, 11.0), Vector3(-2.0, 2.0, 0.0), 65.0)
		"train_enter":
			_camera(Vector3(-56.0, 5.0, 14.0), Vector3(-80.0, 3.0, 0.0), 55.0)
		"train_top":
			_camera(Vector3(-52.0, 30.0, 40.0), Vector3(-84.0, 3.0, 0.0), 55.0)
		"train_warning":
			arena.train.clock_offset_s = s.first_warning_s() + 0.4
			_camera(Vector3(4.0, 4.0, 34.0), Vector3(30.0, 1.0, 0.0), 60.0)
		"train_lamps":
			arena.train.clock_offset_s = s.first_warning_s() + 0.4
			_camera(Vector3(35.0, 2.5, 16.0), Vector3(35.0, 2.2, 0.0), 60.0)


func _camera(from: Vector3, to: Vector3, fov: float) -> void:
	var cam := Camera3D.new()
	cam.fov = fov
	add_child(cam)
	cam.look_at_from_position(from, to)
	cam.current = true


func _exit_tree() -> void:
	if _rig != null:
		_rig.teardown()
