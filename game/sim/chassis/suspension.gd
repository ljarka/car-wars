## Four suspension rays under the wheels (ADR 0002 items 1-2; `wheel_half_track_m` / `_base_m`):
## queried only inside `_integrate_forces` through `state.get_space_state()`, masking `world`.
## Rays start at the body's centre height (never below the ground after a hard landing) and
## reach the mount + rest + wheel radius.
## Each grounded corner applies a spring + damper force at its mount (continuous, time-scale safe).
## Spring speeds are relative to the ground plane under each ray. Bump stop: a corner closing faster
## than it can before static sag + `driving.bump_travel_m` loses `bump_stop_strength` of the excess
## per tick; past it, rebound is damped too (`bump_stop_rebound_damp`): inelastic, no kick off ramps.
## Public: `update(state, body, cfg, vehicle_prefix) -> int` (grounded corners), `grounded`,
## `corner_compression` (PackedFloat32Array of the last tick, 0 = in the air).
class_name Suspension
extends RefCounted

const WORLD_MASK: int = 1
const MIN_GROUND_NORMAL_Y: float = 0.5  # reject slopes steeper than 60 deg (walls, fences, pillars)
const CORNERS: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]

var grounded: int = 0
var corner_compression: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
## Average ground normal of the grounded corners (Vector3.UP when airborne).
var ground_normal: Vector3 = Vector3.UP


func update(state: PhysicsDirectBodyState3D, body: RigidBody3D, cfg: TuningConfig,
		prefix: String) -> int:
	var half_h: float = 0.5 * cfg.get_float(prefix + "body_height_m")
	var rest_m: float = cfg.get_float("driving.suspension_rest_m")
	var reach: float = half_h + rest_m + cfg.get_float("driving.wheel_radius_m")
	var stiffness: float = cfg.get_float("driving.suspension_stiffness")
	var damping: float = cfg.get_float("driving.suspension_damping")
	var stop_at: float = float(ProjectSettings.get_setting("physics/3d/default_gravity")) \
		/ maxf(stiffness, 0.01) + cfg.get_float("driving.bump_travel_m")
	# Time-scale safe (ADR 0002): horizon and decay are in sim time (one 60 Hz tick), not `state.step`.
	var horizon: float = 1.0 / float(Engine.physics_ticks_per_second)
	var step: float = maxf(state.step, 0.00001)
	var rebound_keep: float = cfg.get_float("driving.bump_stop_rebound_damp")
	var bump_rate: float = cfg.get_float("driving.bump_stop_rate")
	var stop_rate: float = (1.0 - pow(1.0 - cfg.get_float("driving.bump_stop_strength"),
		step / horizon)) / step
	var share: float = body.mass / float(CORNERS.size())
	var half_w: float = cfg.get_float(prefix + "wheel_half_track_m")
	var half_l: float = cfg.get_float(prefix + "wheel_half_base_m")
	var xform: Transform3D = state.transform
	var up: Vector3 = xform.basis.y
	var space: PhysicsDirectSpaceState3D = state.get_space_state()
	grounded = 0
	var normal_sum: Vector3 = Vector3.ZERO
	for i: int in CORNERS.size():
		var local: Vector3 = Vector3(CORNERS[i].x * half_w, 0.0, CORNERS[i].y * half_l)
		var from: Vector3 = xform * local
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				from, from - up * reach, WORLD_MASK, [body.get_rid()])
		var hit: Dictionary = space.intersect_ray(query)
		corner_compression[i] = 0.0
		if hit.is_empty():
			continue
		var hit_normal: Vector3 = hit["normal"]
		if hit_normal.y < MIN_GROUND_NORMAL_Y:
			continue
		var compression: float = reach - from.distance_to(hit["position"])
		if compression <= 0.0:
			continue
		grounded += 1
		normal_sum += hit_normal
		corner_compression[i] = compression
		var offset: Vector3 = from - up * half_h - xform.origin
		# Spring speed relative to the ground plane (including moving platforms like `CarLift`).
		var collider_obj: Object = hit.get("collider")
		var surf_vel: Vector3 = collider_obj.get_meta(&"surface_velocity", Vector3.ZERO) if collider_obj is Node else Vector3.ZERO
		var point_velocity: float = (state.get_velocity_at_local_position(offset) - surf_vel).dot(hit_normal) \
			/ maxf(up.dot(hit_normal), MIN_GROUND_NORMAL_Y)
		var spring: float = stiffness * compression
		if compression > stop_at:
			# Stiff bump-stop spring past the arch clearance (holds the body up on slopes and landings).
			spring += stiffness * bump_rate * (compression - stop_at)
		var damp_scale: float = 1.35 if point_velocity > 0.0 \
			else clampf(compression / maxf(rest_m, 0.05), 0.25, 1.0)
		var magnitude: float = (spring - damping * damp_scale * point_velocity) * share
		# Fastest closing speed that still ends this tick at the stop (predictive, no overshoot).
		var allowed: float = -maxf(stop_at - compression, 0.0) / horizon
		if point_velocity < allowed:
			magnitude += (allowed - point_velocity) * stop_rate * share
		elif compression > stop_at and point_velocity > 0.0:
			# Inelastic both ways: the stop gives back no stored energy (no kick off ramps and bumps).
			magnitude -= point_velocity * stop_rate * share * rebound_keep
		if magnitude > 0.0:
			state.apply_force(up * magnitude, offset)
	ground_normal = normal_sum.normalized() if grounded > 0 else Vector3.UP
	return grounded
