## Chase camera rig (specs/game-design.md §10, ADR 0002 item 7): follows the target's
## *interpolated* transform, physics interpolation OFF on the rig, collision ray (excluding the
## target car) and smoothing in `_process` with **unscaled** delta so camera moves keep real-time
## speed during slow-mo. Live `camera.*` tuning, Boost FOV kick, trauma shake (cosmetic, local).
## Look-around: while the target is (nearly) stopped, `orbit(relative_px)` swings the camera around
## it (drag right = the car turns right under the finger); once it moves again the orbit eases
## back behind the car. Public: `target` (Node3D; a ChassisPhysics enables the boost FOV),
## `add_trauma(amount)`, `snap()` (jump to the follow pose), `camera` (the Camera3D child),
## `orbit(relative)`, `can_orbit()`, `orbit_yaw_deg` / `orbit_pitch_deg` (0 = classic chase).
class_name ChaseCamera
extends Node3D

const WORLD_MASK: int = 1
const CAMERA_NEAR_M: float = 0.25
const CAMERA_FAR_M: float = 600.0

@export var target: Node3D = null

var camera: Camera3D
var orbit_yaw_deg: float = 0.0
var orbit_pitch_deg: float = 0.0
var _trauma: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _snap_next: bool = true


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_mode = Node.PROCESS_MODE_ALWAYS
	camera = Camera3D.new()
	camera.name = "Camera3D"
	camera.current = true
	camera.near = CAMERA_NEAR_M
	camera.far = CAMERA_FAR_M
	camera.fov = Tuning.get_float("camera.base_fov_deg")
	add_child(camera)


## Adds screen-shake trauma (0..1, squared for the offset), decays in real time.
func add_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func snap() -> void:
	_snap_next = true
	orbit_yaw_deg = 0.0
	orbit_pitch_deg = 0.0


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	var real_delta: float = delta / maxf(Engine.time_scale, 0.0001)
	var car: Transform3D = target.get_global_transform_interpolated()
	var flat_forward: Vector3 = Vector3(-car.basis.z.x, 0.0, -car.basis.z.z)
	if flat_forward.length() < 0.01:
		flat_forward = Vector3(0.0, 0.0, -1.0)
	flat_forward = flat_forward.normalized()
	_update_orbit(real_delta)
	var distance: float = Tuning.get_float("camera.distance_m")
	var height: float = Tuning.get_float("camera.height_m")
	var desired: Vector3 = car.origin + _orbit_offset(flat_forward, distance, height)
	desired = _avoid_walls(car.origin + Vector3.UP * 0.5, desired)
	var weight: float = 1.0 - exp(-Tuning.get_float("camera.follow_lerp_speed") * real_delta)
	global_position = desired if _snap_next else global_position.lerp(desired, weight)
	_snap_next = false
	# Look slightly ahead/above the car so the view pitches down by ~camera.pitch_deg.
	var look_drop: float = tan(deg_to_rad(Tuning.get_float("camera.pitch_deg"))) * distance
	var look_at_point: Vector3 = car.origin + Vector3.UP * (height - look_drop)
	if global_position.distance_to(look_at_point) > 0.01:
		look_at(look_at_point, Vector3.UP)
	_update_fov(real_delta)
	_update_shake(real_delta)


## Look around a stopped car: a drag of `relative` viewport px (x = around, y = up/down);
## ignored while the target moves faster than `camera.orbit_max_speed_mps`.
func orbit(relative: Vector2) -> void:
	if not can_orbit():
		return
	var width: float = maxf(get_viewport().get_visible_rect().size.x, 1.0)
	var deg_per_px: float = Tuning.get_float("camera.orbit_deg_per_screen") / width
	orbit_yaw_deg = wrapf(orbit_yaw_deg - relative.x * deg_per_px, -180.0, 180.0)
	orbit_pitch_deg = clampf(orbit_pitch_deg + relative.y * deg_per_px,
			Tuning.get_float("camera.orbit_pitch_min_deg") - _base_elevation_deg(),
			Tuning.get_float("camera.orbit_pitch_max_deg") - _base_elevation_deg())


func can_orbit() -> bool:
	var body: RigidBody3D = target as RigidBody3D
	var speed: float = body.linear_velocity.length() if body != null else 0.0
	if target is ChassisPhysics:
		speed = maxf(speed, absf((target as ChassisPhysics).forward_speed()))
	return speed <= Tuning.get_float("camera.orbit_max_speed_mps")


## Moving again: the orbit eases back behind the car (`camera.orbit_return_speed`, 1/s).
func _update_orbit(real_delta: float) -> void:
	if can_orbit():
		return
	var keep: float = exp(-Tuning.get_float("camera.orbit_return_speed") * real_delta)
	orbit_yaw_deg *= keep
	orbit_pitch_deg *= keep


## Chase offset (behind + above) rotated by the orbit around the car; no orbit = classic chase.
func _orbit_offset(flat_forward: Vector3, distance: float, height: float) -> Vector3:
	var radius: float = sqrt(distance * distance + height * height)
	var elevation: float = deg_to_rad(_base_elevation_deg() + orbit_pitch_deg)
	var back: Vector3 = (-flat_forward).rotated(Vector3.UP, deg_to_rad(orbit_yaw_deg))
	return (back * cos(elevation) + Vector3.UP * sin(elevation)) * radius


func _base_elevation_deg() -> float:
	return rad_to_deg(atan2(Tuning.get_float("camera.height_m"), Tuning.get_float("camera.distance_m")))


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
