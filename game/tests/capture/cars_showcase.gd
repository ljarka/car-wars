## Capture scene: showcase of all 5 Blender combat-upgraded cars (front 3/4 top row, rear 3/4
## bottom row) under the shared look environment and sandbox palette.
## `./scripts/capture-scene.sh res://tests/capture/cars_showcase.tscn cars_showcase.png`
extends Node3D

const MODELS: PackedStringArray = [
	"res://assets/generated/cars/prototype.glb",
	"res://assets/generated/cars/crusher.glb",
	"res://assets/generated/cars/interceptor.glb",
	"res://assets/generated/cars/bruiser.glb",
	"res://assets/generated/cars/viper.glb",
]
const SPACING_X: float = 2.6


func _ready() -> void:
	var env_node: WorldEnvironment = WorldEnvironment.new()
	env_node.environment = load("res://assets/look/world_environment_base.tres")
	add_child(env_node)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-42.0, -32.0, 0.0)
	add_child(sun)
	var ground: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(40.0, 40.0)
	ground.mesh = plane
	ground.material_override = load("res://assets/look/surface_ground.tres")
	add_child(ground)

	var mid: float = (MODELS.size() - 1) * 0.5
	for i: int in MODELS.size():
		var x: float = (i - mid) * SPACING_X
		# Top row: front 3/4 view (cars face +Z, turn slightly toward camera).
		var front: Node3D = (load(MODELS[i]) as PackedScene).instantiate()
		front.position = Vector3(x, 0.0, -2.2)
		front.rotation_degrees = Vector3(0.0, -28.0, 0.0)
		add_child(front)
		# Bottom row: rear 3/4 chase-cam view.
		var rear: Node3D = (load(MODELS[i]) as PackedScene).instantiate()
		rear.position = Vector3(x, 0.0, 1.8)
		rear.rotation_degrees = Vector3(0.0, 152.0, 0.0)
		add_child(rear)

	var cam: Camera3D = Camera3D.new()
	cam.fov = 42.0
	add_child(cam)
	cam.look_at_from_position(Vector3(0.0, 4.8, 9.8), Vector3(0.0, 0.5, -0.3))
	cam.current = true
