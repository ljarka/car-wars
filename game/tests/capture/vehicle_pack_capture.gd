## Capture scene (T-027a): vehicle packs next to their base car, settled on flat ground — the
## roster Bruiser, a Kenney-style `.glb` pack on a Bruiser base (longer body, own wheels, base MG)
## and a wheel-less box pack on a Viper base (fallbacks). `PACK_STAGE` shows a damage stage.
## `./scripts/capture-scene.sh res://tests/capture/vehicle_pack_capture.tscn packs.png --frames 90`
extends Node3D

const SPAWN_Y: float = 1.2
const GAP_X: float = 3.2
const CAMERA_POS: Vector3 = Vector3(-7.5, 3.0, 9.5)
const PACK_STAGE: int = 0


func _ready() -> void:
	ChassisFixture.add_light_and_env(self)
	ChassisFixture.build_ground(self)
	PackFixture.cleanup()
	var physics: Dictionary = PackFixture.base_physics(VehicleRegistry.BRUISER)
	physics["half_length_m"] = 2.0
	PackFixture.install("buggy", VehicleRegistry.BRUISER, PackFixture.KENNEY_GLB, physics)
	PackFixture.install("brick", VehicleRegistry.VIPER, "box:", PackFixture.base_physics(VehicleRegistry.VIPER))
	PackLoader.scan(PackFixture.ROOT)
	var ids: PackedStringArray = [VehicleRegistry.BRUISER, "pack.buggy", "pack.brick"]
	for i: int in ids.size():
		var car: ChassisPhysics = VehicleRegistry.instantiate(ids[i], 0)
		car.position = Vector3(0.0, SPAWN_Y, i * GAP_X)
		car.rotation_degrees = Vector3(0.0, 90.0, 0.0)
		add_child(car)
		if i > 0 and PACK_STAGE > 0:
			car.get_node("Visual").call(&"apply_damage_stage", PACK_STAGE)
		_show_markers(car)
	var cam: Camera3D = Camera3D.new()
	add_child(cam)
	cam.look_at_from_position(CAMERA_POS, Vector3(0.0, 0.5, GAP_X))
	cam.current = true


## Small orange dots on the mount markers, so a capture shows where weapon pods would sit.
func _show_markers(car: ChassisPhysics) -> void:
	for child: Node in car.get_children():
		if child is Marker3D:
			var dot: MeshInstance3D = MeshInstance3D.new()
			var sphere: SphereMesh = SphereMesh.new()
			sphere.radius = 0.09
			sphere.height = 0.18
			var mat: StandardMaterial3D = StandardMaterial3D.new()
			mat.albedo_color = Color(1.0, 0.5, 0.0)
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			sphere.material = mat
			dot.mesh = sphere
			(child as Marker3D).add_child(dot)
