## Frozen lake (T-057, Frost Pass): an `Area3D` on layer `hazards` over an elliptical sheet of ice;
## every overlapping `ChassisPhysics` loses grip and traction (`set_on_ice`, `driving.ice_*`) until
## it leaves. Static arena geometry like `WaterZone`: Host and Guest (prediction) derive the same
## state, nothing is replicated. Shape and mesh are built in `_ready` from `size_m` (x, z diameters;
## slightly wavy shore). Prefab `arenas/prefabs/ice_zone.tscn`. Public: `size_m`, `cars_inside()`.
class_name IceZone
extends Area3D

const LAYER_HAZARDS: int = 64
const MASK_VEHICLES: int = 2
const LIFT_M: float = 0.006      # below road strips (>= 0.008) and pads
const SEGMENTS: int = 64
const COLLIDER_POINTS: int = 24
const HEIGHT_M: float = 1.6
## The slippery area ends just inside the painted shore.
const COLLIDER_SCALE: float = 0.95
const MATERIAL: String = "res://assets/look/ice_surface.tres"

@export var size_m: Vector2 = Vector2(56.0, 38.0)

var _inside: Array[ChassisPhysics] = []


func _ready() -> void:
	collision_layer = LAYER_HAZARDS
	collision_mask = MASK_VEHICLES
	monitoring = true
	monitorable = false
	var points := PackedVector3Array()
	for i: int in COLLIDER_POINTS:
		var a: float = TAU * float(i) / float(COLLIDER_POINTS)
		var p := Vector3(cos(a) * size_m.x, 0.0, sin(a) * size_m.y) * 0.5 * COLLIDER_SCALE
		points.append(p + Vector3.DOWN * 0.2)
		points.append(p + Vector3.UP * HEIGHT_M)
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	var col := CollisionShape3D.new()
	col.shape = shape
	add_child(col)
	var mi := MeshInstance3D.new()
	mi.name = "Ice"
	mi.mesh = _ice_mesh()
	mi.material_override = load(MATERIAL) as Material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = LIFT_M
	add_child(mi)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func cars_inside() -> int:
	return _inside.size()


func _on_body_entered(body: Node3D) -> void:
	var car: ChassisPhysics = body as ChassisPhysics
	if car != null and not _inside.has(car):
		_inside.append(car)
		car.set_on_ice(true)


func _on_body_exited(body: Node3D) -> void:
	var car: ChassisPhysics = body as ChassisPhysics
	if car != null and _inside.has(car):
		_inside.erase(car)
		car.set_on_ice(false)


func _exit_tree() -> void:
	for car: ChassisPhysics in _inside:
		if is_instance_valid(car):
			car.set_on_ice(false)
	_inside.clear()


## Flat fan with a point-symmetric wavy shore (even harmonics); UV.x = 0 centre .. 1 shore.
func _ice_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for i: int in SEGMENTS:
		for corner: Vector2 in [Vector2.ZERO, _shore(i), _shore(i + 1)]:
			st.set_uv(Vector2(0.0 if corner == Vector2.ZERO else 1.0, 0.0))
			st.add_vertex(Vector3(corner.x, 0.0, corner.y))
	return st.commit()


func _shore(i: int) -> Vector2:
	var a: float = TAU * float(i % SEGMENTS) / float(SEGMENTS)
	var wave: float = 1.02 + 0.03 * sin(a * 4.0 + 0.7) + 0.02 * sin(a * 10.0 + 2.1)
	return Vector2(cos(a) * size_m.x, sin(a) * size_m.y) * 0.5 * wave
