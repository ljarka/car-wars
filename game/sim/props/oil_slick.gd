## Oil slick hazard (T-049, Scrapyard Ring): a glossy black puddle; a car that drives in skids for
## `driving.oil_slip_s` (`ChassisPhysics.oil_slip`: little lateral grip, weak steering) and gets a
## yaw kick that grows with its speed (`driving.oil_spin`; it spins away from the slick's centre,
## to the side it entered on). Entry only (a car must leave to be kicked again). Static arena
## geometry like `WaterZone`: Host and Guest (prediction) derive the same effect, nothing is
## replicated. Shape and mesh are built in `_ready` from `radius_m` (irregular outline, seeded by
## position). Prefab `arenas/prefabs/oil_slick.tscn`. Public: `radius_m`, `cars_inside()`,
## static `spin_impulse(car_mass, speed, side)`.
class_name OilSlick
extends Area3D

const LAYER_HAZARDS: int = 64
const MASK_VEHICLES: int = 2
const LIFT_M: float = 0.046      # above road strips (<= 0.038), below pickup discs (0.055)
const SEGMENTS: int = 28
const MAX_SPIN_SPEED_MPS: float = 25.0
const SHADER: String = "res://assets/look/oil_slick.gdshader"

@export var radius_m: float = 2.6

var _inside: Array[ChassisPhysics] = []
static var _shared_mat: ShaderMaterial = null


func _ready() -> void:
	collision_layer = LAYER_HAZARDS
	collision_mask = MASK_VEHICLES
	monitoring = true
	monitorable = false
	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius_m * 0.85
	cyl.height = 1.6
	col.shape = cyl
	col.position = Vector3(0.0, 0.6, 0.0)
	add_child(col)
	var mi := MeshInstance3D.new()
	mi.name = "Puddle"
	mi.mesh = _puddle_mesh(hash(Vector2i(roundi(global_position.x * 10.0), roundi(global_position.z * 10.0))))
	mi.material_override = _material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0.0, LIFT_M, 0.0)
	add_child(mi)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func cars_inside() -> int:
	return _inside.size()


## Yaw torque impulse (N m s) for a car of `car_mass` entering at `speed` on `side` (+1 / -1).
static func spin_impulse(car_mass: float, speed: float, side: float) -> Vector3:
	return Vector3.UP * side * car_mass * minf(absf(speed), MAX_SPIN_SPEED_MPS) * Tuning.get_float("driving.oil_spin")


func _on_body_entered(body: Node3D) -> void:
	var car: ChassisPhysics = body as ChassisPhysics
	if car == null or _inside.has(car):
		return
	_inside.append(car)
	car.oil_slip(Tuning.get_float("driving.oil_slip_s"))
	var offset: Vector3 = car.global_position - global_position
	var side: float = signf(offset.dot(car.global_transform.basis.x))
	var v: Vector3 = car.linear_velocity
	car.apply_external_impulse(Vector3.ZERO, spin_impulse(car.mass, Vector2(v.x, v.z).length(),
		side if side != 0.0 else 1.0))


func _on_body_exited(body: Node3D) -> void:
	_inside.erase(body as ChassisPhysics)


## Irregular flat blob (fan), UV.x = radial distance 0..1 for the edge fade.
func _puddle_mesh(seed_: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var radii: PackedFloat32Array = PackedFloat32Array()
	for i: int in SEGMENTS:
		radii.append(radius_m * rng.randf_range(0.72, 1.12))
	for _pass: int in 2:  # smooth the outline
		var sm: PackedFloat32Array = radii.duplicate()
		for i: int in SEGMENTS:
			sm[i] = (radii[(i + SEGMENTS - 1) % SEGMENTS] + radii[i] * 2.0 + radii[(i + 1) % SEGMENTS]) * 0.25
		radii = sm
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for i: int in SEGMENTS:
		var a0: float = TAU * i / SEGMENTS
		var a1: float = TAU * (i + 1) / SEGMENTS
		for p: Array in [[Vector3.ZERO, 0.0], [Vector3(cos(a1), 0.0, sin(a1)) * radii[(i + 1) % SEGMENTS], 1.0],
				[Vector3(cos(a0), 0.0, sin(a0)) * radii[i], 1.0]]:
			st.set_uv(Vector2(p[1], 0.0))
			st.add_vertex(p[0])
	return st.commit()


static func _material() -> ShaderMaterial:
	if _shared_mat != null:
		return _shared_mat
	_shared_mat = ShaderMaterial.new()
	_shared_mat.shader = load(SHADER) as Shader
	return _shared_mat
