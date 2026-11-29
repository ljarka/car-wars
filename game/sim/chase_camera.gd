## Chase camera rig (specs/game-design.md §10, ADR 0002 item 7): follows the target's
## *interpolated* transform, physics interpolation OFF on the rig, collision ray (excluding the
## target car) and smoothing in `_process` with **unscaled** delta so camera moves keep real-time
## speed during slow-mo. Live `camera.*` tuning, Boost FOV kick, trauma shake (cosmetic, local).
## Public: `target` (Node3D; a ChassisPhysics enables the boost FOV), `add_trauma(amount)`,
## `snap()` (jump to the follow pose), `camera` (the Camera3D child).
class_name ChaseCamera
extends Node3D

const WORLD_MASK: int = 1

@export var target: Node3D = null

var camera: Camera3D
var _trauma: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _snap_next: bool = true


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_mode = Node.PROCESS_MODE_ALWAYS
	camera = Camera3D.new()
	camera.name = "Camera3D"
	camera.current = true
	camera.fov = Tuning.get_float("camera.base_fov_deg")
	add_child(camera)


## Adds screen-shake trauma (0..1, squared for the offset), decays in real time.
func add_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func snap() -> void:
	_snap_next = true


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	var real_delta: float = delta / maxf(Engine.time_scale, 0.0001)
	var car: Transform3D = target.get_global_transform_interpolated()
	var flat_forward: Vector3 = Vector3(-car.basis.z.x, 0.0, -car.basis.z.z)
	if flat_forward.length() < 0.01:
		flat_forward = Vector3(0.0, 0.0, -1.0)
	flat_forward = flat_forward.normalized()
	var desired: Vector3 = car.origin - flat_forward * Tuning.get_float("camera.distance_m") \
			+ Vector3.UP * Tuning.get_float("camera.height_m")
	desired = _avoid_walls(car.origin + Vector3.UP * 0.5, desired)
	var weight: float = 1.0 - exp(-Tuning.get_float("camera.follow_lerp_speed") * real_delta)
	global_position = desired if _snap_next else global_position.lerp(desired, weight)
	_snap_next = false
	# Look slightly ahead/above the car so the view pitches down by ~camera.pitch_deg.
	var look_drop: float = tan(deg_to_rad(Tuning.get_float("camera.pitch_deg"))) \
			* Tuning.get_float("camera.distance_m")
	var look_at_point: Vector3 = car.origin + Vector3.UP * (Tuning.get_float("camera.height_m") - look_drop)
	if global_position.distance_to(look_at_point) > 0.01:
		look_at(look_at_point, Vector3.UP)
	_update_fov(real_delta)
	_update_shake(real_delta)


func _avoid_walls(from: Vector3, to: Vector3) -> Vector3:
	var exclude: Array[RID] = []
	if target is CollisionObject3D:
		exclude.append((target as CollisionObject3D).get_rid())
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, WORLD_MASK, exclude)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return to
	var back: Vector3 = (from - to).normalized() * Tuning.get_float("camera.collision_margin_m")
	return (hit["position"] as Vector3) + back


func _update_fov(real_delta: float) -> void:
	var boosting: bool = target is ChassisPhysics and (target as ChassisPhysics).boosting
	var goal: float = Tuning.get_float("camera.base_fov_deg") \
			+ (Tuning.get_float("camera.boost_fov_add_deg") if boosting else 0.0)
	var weight: float = 1.0 - exp(-Tuning.get_float("camera.fov_lerp_speed") * real_delta)
	camera.fov = lerpf(camera.fov, goal, weight)


func _update_shake(real_delta: float) -> void:
	_trauma = maxf(0.0, _trauma - Tuning.get_float("camera.trauma_decay_per_s") * real_delta)
	var amount: float = _trauma * _trauma * Tuning.get_float("camera.shake_intensity")
	camera.position = Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0), 0.0) * amount
