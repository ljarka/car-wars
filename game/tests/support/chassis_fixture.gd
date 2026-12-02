## Test/capture world builders for the chassis (T-004b): flat ground, ramps and a prototype car
## with throw-away primitive visuals. Not used by the game (prefabs arrive in T-007a).
## Public (static): `build_ground(parent, size)`, `build_ramp(parent, origin, length, height,
## width) -> StaticBody3D`, `spawn_car(parent, position, yaw_deg, vehicle_id = "prototype")`,
## `drive(car, throttle, steer)`, `add_light_and_env(parent)`.
class_name ChassisFixture
extends RefCounted

const WORLD_LAYER: int = 1


static func build_ground(parent: Node, size: float = 400.0) -> StaticBody3D:
	var body: StaticBody3D = _static_box(Vector3(size, 1.0, size), Color(0.36, 0.42, 0.33))
	body.name = "Ground"
	body.position = Vector3(0.0, -0.5, 0.0)
	parent.add_child(body)
	return body


## Ramp rising along -Z from `origin` (its low edge) to `height` over `length`.
static func build_ramp(parent: Node, origin: Vector3, length: float, height: float,
		width: float = 8.0) -> StaticBody3D:
	var angle: float = atan2(height, length)
	var slope: float = sqrt(length * length + height * height)
	var body: StaticBody3D = _static_box(Vector3(width, 0.4, slope), Color(0.85, 0.55, 0.2))
	body.name = "Ramp"
	body.rotation = Vector3(angle, 0.0, 0.0)
	# Top surface passes through the low edge at ground level (no step for the wheels to hit).
	var normal: Vector3 = Basis.from_euler(body.rotation).y
	body.position = origin + Vector3(0.0, height * 0.5, -length * 0.5) - normal * 0.2
	parent.add_child(body)
	return body


static func spawn_car(parent: Node, at: Vector3, yaw_deg: float = 0.0,
		vehicle_id: String = "prototype") -> ChassisPhysics:
	var car: ChassisPhysics = ChassisPhysics.new()
	car.vehicle_id = vehicle_id
	car.name = "PrototypeCar" if vehicle_id == "prototype" else vehicle_id.capitalize()
	car.position = at
	car.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	parent.add_child(car)
	var dims: Vector3 = (car.get_node("BodyShape") as CollisionShape3D).shape.get("size")
	car.add_child(_mesh(BoxMesh.new(), dims, Vector3.ZERO, Color(0.9, 0.25, 0.15)))
	car.add_child(_mesh(BoxMesh.new(), Vector3(dims.x * 0.8, dims.y * 0.6, dims.z * 0.45),
			Vector3(0.0, dims.y * 0.75, 0.15 * dims.z), Color(0.2, 0.24, 0.3)))
	var wheel_r: float = Tuning.get_float("driving.wheel_radius_m")
	var wheel_y: float = -0.5 * dims.y - Tuning.get_float("driving.suspension_rest_m") * 0.5
	for corner: Vector2 in Suspension.CORNERS:
		var wheel: CylinderMesh = CylinderMesh.new()
		wheel.top_radius = wheel_r
		wheel.bottom_radius = wheel_r
		wheel.height = 0.3
		var mi: MeshInstance3D = _mesh(wheel, Vector3.ONE, Vector3(corner.x * dims.x * 0.5,
				wheel_y, corner.y * dims.z * 0.5), Color(0.08, 0.08, 0.09))
		mi.rotation = Vector3(0.0, 0.0, PI * 0.5)
		car.add_child(mi)
	if vehicle_id == "crusher":  # bare Crusher: the Compactor needs its bay (T-013)
		var bay := Marker3D.new()
		bay.name = "CompactorBay"
		bay.position = Vector3(0.0, 0.7, -3.5)
		car.add_child(bay)
	return car


static func drive(car: ChassisPhysics, throttle: float, steer: float = 0.0) -> void:
	var input: PlayerInput = PlayerInput.new()
	input.throttle = throttle
	input.steer = steer
	car.set_input(input)


static func add_light_and_env(parent: Node) -> void:
	var env: WorldEnvironment = WorldEnvironment.new()
	var environment: Environment = Environment.new()
	var sky: Sky = Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = environment
	parent.add_child(env)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, 35.0, 0.0)
	sun.shadow_enabled = true
	parent.add_child(sun)


static func _static_box(size: Vector3, color: Color) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = WORLD_LAYER
	body.collision_mask = 0
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.add_child(_mesh(BoxMesh.new(), size, Vector3.ZERO, color))
	return body


static func _mesh(mesh: PrimitiveMesh, size: Vector3, offset: Vector3, color: Color) -> MeshInstance3D:
	if mesh is BoxMesh:
		(mesh as BoxMesh).size = size
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.7
	mesh.material = material
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = offset
	return mi


## Adds the five weapon mount markers (`WeaponRegistry.mount_name`) a real car scene has.
static func add_weapon_mounts(car: Node3D) -> void:
	var spots: Dictionary = {
		"HoodMount": Vector3(0.0, 0.75, -1.0), "RoofMount": Vector3(0.0, 0.75, 0.0),
		"TrunkMount": Vector3(0.0, 0.6, 1.2), "LeftMount": Vector3(-0.6, 0.6, -0.9),
		"RightMount": Vector3(0.6, 0.6, -0.9),
	}
	for mname: String in spots:
		if car.get_node_or_null(mname) == null:
			var m := Marker3D.new()
			m.name = mname
			m.position = spots[mname] as Vector3
			car.add_child(m)
