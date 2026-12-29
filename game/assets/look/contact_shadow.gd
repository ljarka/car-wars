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

var floor_node: Node3D = null

var _strength: float = 0.0

@onready var _quad: MeshInstance3D = $Quad


func _ready() -> void:
	_quad.top_level = true
	_quad.visible = false
	process_priority = 1  # after the car's own visuals


func _process(_delta: float) -> void:
	var up: Vector3 = global_basis.y.normalized()
	var ground: Plane = _ground_plane(up)
	var gap: float = REACH_M
	if ground.normal != Vector3.ZERO:
		gap = ground.distance_to(global_position) / ground.normal.dot(up)
	_strength = pow(maxf(1.0 - absf(gap) / REACH_M, 0.0), FADE_POWER)
	_quad.visible = _strength > 0.0 and is_visible_in_tree()
	if not _quad.visible:
		return
	# The car's own axes, slid along `up` onto the ground plane.
	var x: Vector3 = _on_plane(global_basis.x, up, ground.normal)
	var z: Vector3 = _on_plane(global_basis.z, up, ground.normal)
	_quad.global_transform = Transform3D(Basis(x, ground.normal, z), global_position - up * gap)
	_quad.set_instance_shader_parameter(&"strength", _strength)


## 0 = no shadow (car in the air or on its roof), 1 = the car stands on the ground.
func strength() -> float:
	return _strength


func _on_plane(axis: Vector3, up: Vector3, normal: Vector3) -> Vector3:
	return axis - up * (axis.dot(normal) / up.dot(normal))


## Zero normal = no ground in reach.
func _ground_plane(up: Vector3) -> Plane:
	if floor_node != null:
		return Plane(floor_node.global_basis.y.normalized(), floor_node.global_position)
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var normal: Vector3 = Vector3.ZERO
	var point: Vector3 = Vector3.ZERO
	var hits: int = 0
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var at: Vector3 = to_global(Vector3(corner.x * SIZE.x, 0.0, corner.y * SIZE.y) * RAY_SPREAD)
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				at + up * REACH_M, at - up * REACH_M, WORLD_MASK)
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty() or (hit["normal"] as Vector3).dot(up) < MIN_SLOPE_DOT:
			continue
		normal += hit["normal"] as Vector3
		point += hit["position"] as Vector3
		hits += 1
	if hits == 0:
		return Plane(Vector3.ZERO, 0.0)
	return Plane(normal.normalized(), point / float(hits))
