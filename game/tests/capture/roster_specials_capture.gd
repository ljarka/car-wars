## Capture scene (T-014): Interceptor, Bruiser and Viper on wheels, each P1 car firing its Special
## at its P2 twin (both trims in frame) — Twin Plasma beams, Bass Quake rings, Swarm Storm rockets
## mid-effect, P2 cars at half HP (damage stage) — under the shared look environment.
## `./scripts/capture-scene.sh res://tests/capture/roster_specials_capture.tscn roster_specials.png --frames 44`
extends Node3D

const LANES: PackedStringArray = ["interceptor", "bruiser", "viper"]
const LANE_X: float = 16.0
const FIRE_AT: Dictionary = {"viper": 22, "interceptor": 36, "bruiser": 34}

var _rigs: Array[CombatRig] = []
var _frame: int = 0


func _ready() -> void:
	var env_node := WorldEnvironment.new()
	env_node.environment = load("res://assets/look/world_environment_base.tres")
	add_child(env_node)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-42.0, -32.0, 0.0)
	add_child(sun)
	ChassisFixture.build_ground(self, 120.0)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(120.0, 120.0)
	ground.mesh = plane
	ground.material_override = load("res://assets/look/surface_ground.tres")
	ground.position.y = 0.01
	add_child(ground)
	for i: int in LANES.size():
		var x: float = (float(i) - 1.0) * LANE_X
		var p1: ChassisPhysics = _car(LANES[i], 0, Vector3(x, 1.4, 0.0), 0.0)
		var p2: ChassisPhysics = _car(LANES[i], 1, Vector3(x, 1.4, -7.0), 90.0)
		var rig := CombatRig.new()
		add_child(rig)
		rig.setup([p1, p2], [BoostMeter.new(Tuning.config), BoostMeter.new(Tuning.config)], [], 5)
		rig.loadouts[0].add_charges(2)
		_rigs.append(rig)
	var cam := Camera3D.new()
	cam.fov = 60.0
	add_child(cam)
	cam.look_at_from_position(Vector3(0.0, 15.0, 15.0), Vector3(0.0, 0.0, -4.0))
	cam.current = true


func _process(_delta: float) -> void:
	_frame += 1
	if _frame == 6:  # P2 twins at half HP: their damage stage shows next to the effect
		for rig: CombatRig in _rigs:
			rig.hulls[1].apply_damage(roundi(rig.hulls[1].max_hp * 0.5), "capture")
	for i: int in LANES.size():
		if _frame == int(FIRE_AT[LANES[i]]):
			var inp := PlayerInput.new()
			inp.special_counter = 1
			_rigs[i].step_slot(0, inp, PlayerInput.new(), 1.0 / 60.0)


func _exit_tree() -> void:
	for rig: CombatRig in _rigs:
		rig.teardown()


func _car(id: String, slot: int, at: Vector3, yaw: float) -> ChassisPhysics:
	var car: ChassisPhysics = VehicleRegistry.instantiate(id, slot)
	car.position = at
	car.rotation_degrees = Vector3(0.0, yaw, 0.0)
	add_child(car)
	return car
