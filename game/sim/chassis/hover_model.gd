## Drone / hovercraft flight (T-053 Drone Crate): replaces `Suspension` + `DriveModel` while
## `ChassisPhysics.hovering`. Forces and torques only (time-scale safe, ADR 0002).
## Height: five rays straight down (centre + wheel corners, `driving.hover_reach_m`) find the highest
## ground; a spring + damper holds the body centre `driving.hover_height_m` above it. No ground in
## reach: lift cancels most of gravity and the sink speed settles at `driving.hover_fall_mps`
## (a slow descent off a roof). Never pushes the car down harder than gravity.
## Drive: thrust toward the throttle's share of `hover_max_speed_mps` (reverse `hover_reverse_speed_mps`),
## coasting with `hover_coast_drag` and sliding sideways (low `hover_lateral_grip`) like a hovercraft;
## the yaw rate follows the steer at any speed (turns on the spot). The body leans into turns
## (`hover_bank_deg`) and dips its nose under thrust (`hover_pitch_deg`), self-levelling otherwise.
## Public: `apply(state, body, input, cfg, prefix, speed_mult)`, `has_ground`, `ground_distance`,
## `forward_speed`.
class_name HoverModel
extends RefCounted

const WORLD_MASK: int = 1
const PROBES: Array[Vector2] = [Vector2(0, 0), Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1),
	Vector2(1, 1)]
## Strongest lift (in g) the height spring may use (a hard landing onto a ledge never launches).
const MAX_LIFT_G: float = 3.0

var has_ground: bool = false
## Height of the body centre over the highest ground under it (`INF` when none in reach).
var ground_distance: float = INF
var forward_speed: float = 0.0


func apply(state: PhysicsDirectBodyState3D, body: RigidBody3D, input: PlayerInput,
		cfg: TuningConfig, prefix: String, speed_mult: float) -> void:
	var gravity: float = float(ProjectSettings.get_setting("physics/3d/default_gravity"))
	var xf: Transform3D = state.transform
	var fwd: Vector3 = Vector3(-xf.basis.z.x, 0.0, -xf.basis.z.z)
	fwd = fwd.normalized() if fwd.length_squared() > 0.0001 else Vector3.FORWARD
	var right: Vector3 = fwd.cross(Vector3.UP)
	var surface_vy: float = _probe(state, body, cfg, prefix, fwd, right)
	var mass: float = body.mass
	var vel: Vector3 = state.linear_velocity
	var lift: float
	if has_ground:
		lift = gravity + cfg.get_float("driving.hover_stiffness") \
			* (cfg.get_float("driving.hover_height_m") - ground_distance) \
			- cfg.get_float("driving.hover_damping") * (vel.y - surface_vy)
	else:
		lift = gravity + (-cfg.get_float("driving.hover_fall_mps") - vel.y) \
			* cfg.get_float("driving.hover_fall_response")
	state.apply_central_force(Vector3.UP * mass * clampf(lift, 0.0, MAX_LIFT_G * gravity))

	var throttle: float = clampf(input.throttle, -1.0, 1.0) if input != null else 0.0
	var steer: float = clampf(input.steer, -1.0, 1.0) if input != null else 0.0
	forward_speed = vel.dot(fwd)
	var thrust: float = cfg.get_float("driving.hover_thrust_mps2")
	var accel: float = -forward_speed * cfg.get_float("driving.hover_coast_drag")
	if absf(throttle) > 0.01:
		var top: float = cfg.get_float("driving.hover_max_speed_mps") if throttle > 0.0 \
			else cfg.get_float("driving.hover_reverse_speed_mps")
		var target: float = top * speed_mult * throttle
		accel = clampf((target - forward_speed) * cfg.get_float("driving.hover_speed_response"),
				-thrust, thrust)
	var lateral: float = vel.dot(right)
	state.apply_central_force((fwd * accel - right * lateral * cfg.get_float("driving.hover_lateral_grip")) * mass)

	# Yaw follows the steer at any speed (reversing flips it, like the car).
	var direction: float = -1.0 if throttle < 0.0 and forward_speed < 0.0 else 1.0
	var target_yaw: float = -steer * deg_to_rad(cfg.get_float("driving.hover_turn_speed_deg")) * direction
	var av: Vector3 = state.angular_velocity
	var yaw_accel: float = (target_yaw - av.y) * cfg.get_float("driving.hover_yaw_response")
	# Attitude: lean into the turn and dip the nose with the thrust, otherwise level.
	var bank: float = tan(deg_to_rad(cfg.get_float("driving.hover_bank_deg"))) * steer
	var pitch: float = tan(deg_to_rad(cfg.get_float("driving.hover_pitch_deg"))) * clampf(accel / maxf(thrust, 0.01), -1.0, 1.0)
	var target_up: Vector3 = (Vector3.UP + right * bank + fwd * pitch).normalized()
	var up: Vector3 = xf.basis.y.normalized()
	var err: Vector3 = up.cross(target_up)
	if up.dot(target_up) < 0.0:  # upside down: full-strength roll back over
		err = err.normalized() if err.length_squared() > 0.0001 else fwd
	var tilt_rate: Vector3 = av - Vector3.UP * av.y
	var ang: Vector3 = err * cfg.get_float("driving.hover_level_stiffness") \
		- tilt_rate * cfg.get_float("driving.hover_level_damping") + Vector3.UP * yaw_accel
	state.apply_torque(state.inverse_inertia_tensor.inverse() * ang)


## Casts the probes; sets `has_ground` / `ground_distance`, returns the ground's vertical speed
## (moving platforms such as `CarLift` publish `surface_velocity`).
func _probe(state: PhysicsDirectBodyState3D, body: RigidBody3D, cfg: TuningConfig, prefix: String,
		fwd: Vector3, right: Vector3) -> float:
	var reach: float = cfg.get_float("driving.hover_reach_m")
	var half_w: float = cfg.get_float(prefix + "wheel_half_track_m")
	var half_l: float = cfg.get_float(prefix + "wheel_half_base_m")
	var space: PhysicsDirectSpaceState3D = state.get_space_state()
	var origin: Vector3 = state.transform.origin
	ground_distance = INF
	var surface_vy: float = 0.0
	for p: Vector2 in PROBES:
		var from: Vector3 = origin + right * p.x * half_w - fwd * p.y * half_l
		var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * reach, WORLD_MASK,
				[body.get_rid()])
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty() or (hit["normal"] as Vector3).y < Suspension.MIN_GROUND_NORMAL_Y:
			continue
		var d: float = from.y - (hit["position"] as Vector3).y
		if d < ground_distance:
			ground_distance = d
			var collider: Object = hit.get("collider")
			surface_vy = (collider.get_meta(&"surface_velocity", Vector3.ZERO) as Vector3).y \
				if collider is Node else 0.0
	has_ground = ground_distance < INF
	return surface_vy
