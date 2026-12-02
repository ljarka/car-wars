## Capture scene (T-016b): Prairie Farm — `wide` (overview), `barn_chase` (real ChaseCamera
## driving straight through the central barn toward the Golden Crate), `pond_splash` (driving
## through the south pond with water splash VFX).
extends Node3D

@export_enum("wide", "barn_chase", "pond_splash") var mode: String = "wide"

var _rig: CombatRig = null
var _car: ChassisPhysics = null


func _ready() -> void:
	var arena: PrairieFarm = (load(ArenaRegistry.scene_path(ArenaRegistry.PRAIRIE_FARM)) as PackedScene).instantiate() as PrairieFarm
	add_child(arena)
	var spawns: Array[Transform3D] = ArenaBuilder.spawn_points(arena.layout)
	var cars: Array[ChassisPhysics] = []
	for slot: int in 2:
		var car: ChassisPhysics = VehicleRegistry.instantiate(["bruiser", "viper"][slot], slot)
		car.transform = spawns[slot]
		add_child(car)
		cars.append(car)
	_car = cars[0]
	_rig = CombatRig.new()
	add_child(_rig)
	_rig.setup(cars, [BoostMeter.new(Tuning.config), BoostMeter.new(Tuning.config)],
			ArenaBuilder.pad_specs(arena.layout), 5, null, ArenaBuilder.prop_specs(arena.layout))
	if mode == "wide":
		var cam := Camera3D.new()
		cam.fov = 55.0
		add_child(cam)
		cam.look_at_from_position(Vector3(64.0, 44.0, 82.0), Vector3(0.0, 1.0, 0.0))
		cam.current = true
	else:
		var start_z: float = 12.0 if mode == "barn_chase" else 34.0
		_car.position = Vector3(0.0, 1.2, start_z)
		_car.rotation_degrees = Vector3.ZERO
		var chase := ChaseCamera.new()
		chase.target = _car
		add_child(chase)
		chase.snap()
		chase.camera.current = true
		var inp := PlayerInput.new()
		inp.throttle = 1.0
		_car.set_input(inp)


func _exit_tree() -> void:
	if _rig != null:
		_rig.teardown()
