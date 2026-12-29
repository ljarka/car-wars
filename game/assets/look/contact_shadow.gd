## Soft dark patch under a car (T-069), drawn as one flat transparent quad. It replaced a `Decal`: a
## decal that touches the ground, one mesh of several hundred metres, makes every ground pixel run
## the renderer's decal loop. Each frame four rays down the car's up axis find the ground and the
## quad lies on their common plane; it fades out as the car leaves the ground, like the decal did.
## The node keeps the car's own size in its `scale`; its parent (`Visual`) sits at ground height.
## Public: `floor_node` (a flat floor without collision, e.g. the garage turntable), `strength()`.
class_name ContactShadow
extends Node3D

const SIZE: Vector2 = Vector2(2.3, 3.5)
const REACH_M: float = 1.0        # no shadow when the ground is further than this
const FADE_POWER: float = 0.6
const RAY_SPREAD: float = 0.35    # ray distance from the centre, as a share of the size
const MIN_SLOPE_DOT: float = 0.3  # a steeper surface is a wall beside the car
const WORLD_MASK: int = 1
const CORNERS: Array[Vector2] = [
	Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(-1.0, 1.0), Vector2(1.0, 1.0),
]

var floor_node: Node3D = null

var _strength: float = 0.0
var _query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()

@onready var _quad: MeshInstance3D = $Quad


func _ready() -> void:
	_quad.top_level = true
	_quad.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_quad.visible = false
	_query.collision_mask = WORLD_MASK
	process_priority = 1  # after the car's own visuals


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		_strength = 0.0
		_quad.visible = false
		return
	var has_floor: bool = floor_node != null and is_instance_valid(floor_node)
	var xf: Transform3D = global_transform if has_floor else get_global_transform_interpolated()
	var up: Vector3 = xf.basis.y.normalized()
	var ground: Plane = _ground_plane(xf, up, has_floor)
	var up_dot: float = ground.normal.dot(up)
	var gap: float = REACH_M
	if up_dot >= MIN_SLOPE_DOT:
		gap = ground.distance_to(xf.origin) / up_dot
	_strength = pow(maxf(1.0 - absf(gap) / REACH_M, 0.0), FADE_POWER)
	_quad.visible = _strength > 0.0
	if not _quad.visible:
		return
	# The car's own axes, slid along `up` onto the ground plane.
	var x: Vector3 = _on_plane(xf.basis.x, up, ground.normal, up_dot)
	var z: Vector3 = _on_plane(xf.basis.z, up, ground.normal, up_dot)
	_quad.global_transform = Transform3D(Basis(x, ground.normal, z), xf.origin - up * gap)
	_quad.set_instance_shader_parameter(&"strength", _strength)


## 0 = no shadow (car in the air or on its roof), 1 = the car stands on the ground.
func strength() -> float:
	return _strength


func _on_plane(axis: Vector3, up: Vector3, normal: Vector3, up_dot: float) -> Vector3:
	return axis - up * (axis.dot(normal) / up_dot)


## Zero normal = no ground in reach.
func _ground_plane(xf: Transform3D, up: Vector3, has_floor: bool) -> Plane:
	if has_floor:
		return Plane(floor_node.global_basis.y.normalized(), floor_node.global_position)
	var world: World3D = get_world_3d()
	if world == null or world.direct_space_state == null:
		return Plane(Vector3.ZERO, 0.0)
	var space: PhysicsDirectSpaceState3D = world.direct_space_state
	var normal: Vector3 = Vector3.ZERO
	var point: Vector3 = Vector3.ZERO
	var hits: int = 0
	for corner: Vector2 in CORNERS:
		var at: Vector3 = xf * (Vector3(corner.x * SIZE.x, 0.0, corner.y * SIZE.y) * RAY_SPREAD)
		_query.from = at + up * REACH_M
		_query.to = at - up * REACH_M
		var hit: Dictionary = space.intersect_ray(_query)
		if hit.is_empty() or (hit["normal"] as Vector3).dot(up) < MIN_SLOPE_DOT:
			continue
		normal += hit["normal"] as Vector3
		point += hit["position"] as Vector3
		hits += 1
	if hits == 0:
		return Plane(Vector3.ZERO, 0.0)
	return Plane(normal.normalized(), point / float(hits))
