## Look-dev close-up of one roster car in game (T-043), under the sandbox palette. Env `CW_CAR`
## (`prototype|crusher|interceptor|bruiser|viper`, default interceptor) and `CW_CAR_VIEW`:
## `front` (front 3/4), `rear` (rear 3/4), `side`, `top`, `nose` / `nose34` / `lamp` (close on the front),
## `under` (car upside down, as after a roll). `CW_HOVER=1`: Drone Crate look (T-053).
## `CW_GLB=/abs/model.glb` shows a vehicle-pack model instead (no physics; packs face +Z);
## `CW_PACK_DIR=/abs/<pack>` loads a whole pack through `PackLoader` (T-044) and shows it in game.
## `CW_CAR=viper CW_CAR_VIEW=under ./scripts/capture-scene.sh res://tests/capture/car_closeup.tscn out.png --frames 20`
extends Node3D

const VIEWS: Dictionary = {
	"front": [Vector3(-3.2, 1.6, -4.4), Vector3(0.0, 0.55, 0.0)],
	"rear": [Vector3(3.4, 1.9, 4.2), Vector3(0.0, 0.55, 0.0)],
	"side": [Vector3(5.6, 0.9, 0.0), Vector3(0.0, 0.6, 0.0)],
	"top": [Vector3(2.2, 4.6, 2.6), Vector3(0.0, 0.4, 0.0)],
	"nose": [Vector3(0.0, 0.75, -4.6), Vector3(0.0, 0.55, 0.0)],
	"nose34": [Vector3(-1.9, 0.8, -3.6), Vector3(0.0, 0.5, -1.2)],
	"lamp": [Vector3(-1.45, 0.75, -3.1), Vector3(-0.5, 0.45, -1.9)],
	"bumper": [Vector3(0.9, 0.7, 3.6), Vector3(0.0, 0.45, 1.9)],
	"under": [Vector3(2.4, 4.4, 2.8), Vector3(0.0, 0.9, 0.0)],
}


func _ready() -> void:
	var look: ArenaLook = ArenaLook.new()
	look.base_environment = load("res://assets/look/world_environment_base.tres")
	look.palette = load("res://assets/look/sandbox_palette.tres")
	add_child(look)
	var ground: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(60.0, 1.0, 60.0)
	shape.shape = box
	shape.position.y = -0.5
	ground.add_child(shape)
	var mesh: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(60.0, 60.0)
	mesh.mesh = plane
	mesh.material_override = load("res://assets/look/surface_ground.tres")
	ground.add_child(mesh)
	add_child(ground)
	var view: String = OS.get_environment("CW_CAR_VIEW")
	var car: Node3D = _pack_model(OS.get_environment("CW_GLB"))
	var pack_dir: String = OS.get_environment("CW_PACK_DIR")
	var pack_id: String = ""
	if not pack_dir.is_empty():
		var problems: PackedStringArray = PackLoader.load_pack(pack_dir)
		print("PACK problems: ", problems)
		var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(pack_dir.path_join("manifest.json")))
		pack_id = PackManifest.ID_PREFIX + str(manifest.get("id", pack_dir.get_file()))
	if car == null:
		var id: String = pack_id if VehicleRegistry.has(pack_id) else OS.get_environment("CW_CAR")
		var chassis: ChassisPhysics = VehicleRegistry.instantiate(id if not id.is_empty() else VehicleRegistry.INTERCEPTOR, 0)
		chassis.freeze = true
		chassis.position = Vector3(0.0, 0.62, 0.0)
		car = chassis
	if OS.get_environment("CW_HOVER") == "1" and car is ChassisPhysics:  # T-053 drone look (frozen, lifted)
		(car as ChassisPhysics).hovering = true
		car.position.y += 0.9
	if view == "under":
		car.position.y += 1.25 if car is ChassisPhysics else 1.45
		car.rotation_degrees = Vector3(0.0, car.rotation_degrees.y, 180.0)
	add_child(car)
	var v: Array = VIEWS.get(view, VIEWS["front"])
	var cam: Camera3D = Camera3D.new()
	cam.fov = 40.0
	add_child(cam)
	cam.look_at_from_position(v[0] as Vector3, v[1] as Vector3)
	cam.current = true


func _pack_model(path: String) -> Node3D:
	if path.is_empty():
		return null
	var doc: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	if doc.append_from_file(path, state) != OK:
		return null
	var root: Node3D = doc.generate_scene(state) as Node3D
	root.rotation_degrees.y = 180.0  # pack noses point +Z; roster cars face -Z here
	return root
