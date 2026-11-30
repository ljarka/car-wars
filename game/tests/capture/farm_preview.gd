## Look-dev capture of the Prairie Farm kit (ADR 0017; the arena itself is T-016b): barn,
## shallow pond, silo, windmill, hay bales and ranch fences under `farm_palette.tres`.
## `mode`: `wide` (static overview) or `drive` (prototype car drives through the pond toward the
## barn, chase view). E.g. `./scripts/capture-scene.sh res://tests/capture/farm_drive.tscn
## farm_drive.png --frames 200`.
extends Node3D

const KIT: String = "res://assets/generated/farm_kit/"
const CAR: String = "res://vehicles/prototype/prototype_car.tscn"
const CHASE_OFFSET: Vector3 = Vector3(0.0, 3.2, 8.5)

@export_enum("wide", "drive") var mode: String = "wide"

var _car: ChassisPhysics
var _camera: Camera3D


func _ready() -> void:
	var look: ArenaLook = ArenaLook.new()
	look.base_environment = load("res://assets/look/world_environment_base.tres")
	look.palette = load("res://assets/look/farm_palette.tres")
	add_child(look)
	var ground: StaticBody3D = ChassisFixture.build_ground(self, 400.0)
	for child: Node in ground.find_children("*", "MeshInstance3D", true, false):
		(child as MeshInstance3D).material_override = load("res://assets/look/surface_ground.tres")
	_place("res://arenas/prefabs/barn.tscn", Vector3(0, 0, -32), 0.0)
	_place("res://arenas/prefabs/water_pool.tscn", Vector3(0, 0, 0), 0.0)
	_place(KIT + "silo.glb", Vector3(-15, 0, -40), 0.0)
	_place(KIT + "silo.glb", Vector3(-21, 0, -34), 0.0, 0.8)
	_place(KIT + "windmill.glb", Vector3(20, 0, -14), 0.6)
	for b: Vector3 in [Vector3(10, 0, -20), Vector3(11.8, 0, -19), Vector3(-11, 0, 8),
			Vector3(14, 0, 14), Vector3(15.5, 0, 12.6)]:
		_place(KIT + "hay_bale.glb", b, b.x * 0.3)
	_place(KIT + "ranch_fence.glb", Vector3(0, 0, -62), 0.0)
	_place(KIT + "ranch_fence.glb", Vector3(-40, 0, -22), PI / 2)
	_place(KIT + "ranch_fence.glb", Vector3(40, 0, -22), PI / 2)
	_car = (load(CAR) as PackedScene).instantiate() as ChassisPhysics
	_car.position = Vector3(0, 1.2, 42) if mode == "drive" else Vector3(5, 1.2, 10)
	add_child(_car)
	_camera = Camera3D.new()
	_camera.fov = 65.0
	add_child(_camera)
	if mode == "wide":
		_camera.position = Vector3(26, 11, 32)
		_camera.look_at(Vector3(0, 2, -14))
	else:
		var input: PlayerInput = PlayerInput.new()
		input.throttle_state = ThrottleStateMachine.State.DRIVE
		_car.set_input(input)


func _place(path: String, pos: Vector3, yaw: float, scale_f: float = 1.0) -> void:
	var node: Node3D = (load(path) as PackedScene).instantiate() as Node3D
	node.position = pos
	node.rotation.y = yaw
	node.scale = Vector3.ONE * scale_f
	add_child(node)


func _process(_delta: float) -> void:
	if mode == "drive" and _car != null:
		var target: Vector3 = _car.global_position
		_camera.global_position = target + CHASE_OFFSET
		_camera.look_at(target + Vector3(0, 1.0, -6.0))
