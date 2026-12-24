## Arcade drive forces (ADR 0002 item 1, specs/game-design.md §2.2/§4.1): analog throttle lever
## (`PlayerInput.throttle`): > 0 drives toward that share of the top speed, 0 brakes and holds, < 0
## brakes (scaled) above `driving.brake_to_reverse_speed_mps`, below it reverses toward that share
## of `reverse_speed`; lateral grip (lower
## while drifting) and speed-scaled turning through yaw torque. Forces only (never per-tick
## impulses); scaled by the grounded share of the four corners. The drive force acts at the tyres,
## below the centre of mass: a pitch torque (`driving.pitch_transfer_height_m`) lifts the nose
## under throttle and dips it under braking, and the springs absorb it (load transfer).
## Uphill the target speed drops with the grade (`driving.uphill_speed_loss`), so the car slows
## on a climb instead of the engine holding (or still raising) its speed; downhill it rises
## (`driving.downhill_speed_gain`, capped at `MAX_SLOPE_MULT`), so the car runs faster down a hill.
## Boost from a standstill: `boost_throttle` (`driving.boost_idle_throttle` while boosting) is the
## least forward throttle, so a held car still lurches forward when the lever is not pushed.
## Moving ground (T-035 conveyor belt): every speed is measured relative to `ground_velocity`, so a
## held car rides along and the throttle adds to the belt's speed.
## Oil (T-049 `OilSlick`): while `slip_left_s` > 0 the lateral grip drops to
## `driving.oil_grip_mult` and the steering's yaw authority to `driving.oil_steer_mult` (a skid).
## Ice (T-057 `IceZone`): while `ice_zones` > 0 the lateral grip drops to `driving.ice_grip_mult` and
## engine / brake force to `driving.ice_traction_mult`; steering keeps its yaw, so the car slides.
## Public: `apply(state, body, input, cfg, prefix, grounded_ratio, speed_mult, grip_mult,
## ground_normal, boost_throttle, ground_velocity) -> void`,
## `drifting`, `forward_speed`, `slip_left_s`, `ice_zones`.
class_name DriveModel
extends RefCounted

## Steepest climbs still keep this share of the target speed (the car never stalls on a hill).
const MIN_CLIMB_MULT: float = 0.25
## Steepest descents raise the target speed at most this much.
const MAX_SLOPE_MULT: float = 1.5
## Traction share kept when driving directly against a moving conveyor belt.
const AGAINST_BELT_SPEED_MULT: float = 0.72

var drifting: bool = false
var forward_speed: float = 0.0
var slip_left_s: float = 0.0
## Overlapping `IceZone`s (static arena geometry: Host and Guest derive it identically).
var ice_zones: int = 0


func apply(state: PhysicsDirectBodyState3D, body: RigidBody3D, input: PlayerInput,
		cfg: TuningConfig, prefix: String, grounded_ratio: float, speed_mult: float,
		grip_mult: float = 1.0, ground_normal: Vector3 = Vector3.UP, boost_throttle: float = 0.0,
		ground_velocity: Vector3 = Vector3.ZERO) -> void:
	var basis: Basis = state.transform.basis
	var forward: Vector3 = -basis.z
	var right: Vector3 = basis.x
	var velocity: Vector3 = state.linear_velocity - ground_velocity
	forward_speed = velocity.dot(forward)
	var lateral_speed: float = velocity.dot(right)
	var steer: float = clampf(input.steer if input != null else 0.0, -1.0, 1.0)
	var throttle: float = clampf(input.throttle, -1.0, 1.0) if input != null else 0.0
	if throttle >= 0.0:
		throttle = maxf(throttle, boost_throttle)
	drifting = grounded_ratio > 0.0 and absf(steer) >= cfg.get_float("driving.drift_steer_threshold") \
			and absf(forward_speed) >= cfg.get_float("driving.drift_min_speed_mps") and throttle > 0.0
	if grounded_ratio <= 0.0:
		return
	var mass: float = body.mass
	var drive_forward: Vector3 = forward.slide(ground_normal)
	drive_forward = drive_forward.normalized() if drive_forward.length_squared() > 0.0001 else forward
	# Grade of the way the car drives (forward or in reverse; + = climbing). Climbing lowers the
	# target by `uphill_speed_loss` x sin(grade) and only gravity slows the car to it, never the
	# engine; descending raises it by `downhill_speed_gain` x sin(grade).
	var grade: float = drive_forward.y * signf(throttle)
	var slope_mult: float = clampf(1.0 - cfg.get_float("driving.uphill_speed_loss") * maxf(grade, 0.0)
			+ cfg.get_float("driving.downhill_speed_gain") * maxf(-grade, 0.0), MIN_CLIMB_MULT, MAX_SLOPE_MULT)
	# Longitudinal: taper toward the target speed so the car settles at it.
	var force: float = 0.0
	if throttle > 0.0:
		var top: float = cfg.get_float(prefix + "max_speed") * speed_mult
		var engine: float = cfg.get_float(prefix + "engine_force")
		var against_belt: bool = ground_velocity.dot(drive_forward) < -0.5
		var eff_top: float = top * (AGAINST_BELT_SPEED_MULT if against_belt else 1.0)
		var overspeed: float = forward_speed - eff_top * throttle
		if overspeed > 0.0 and against_belt:
			# Fighting an opposing conveyor belt: tyres drag hard with brake_force so entry slows immediately.
			var brake: float = cfg.get_float(prefix + "brake_force")
			force = -brake * clampf(overspeed / maxf(eff_top * 0.25, 1.0), 0.0, 1.0)
		else:
			force = maxf(engine * _taper(eff_top * throttle * slope_mult - forward_speed, eff_top, cfg),
					minf(engine * _taper(eff_top * throttle - forward_speed, eff_top, cfg), 0.0))
	elif throttle < 0.0 and forward_speed > cfg.get_float("driving.brake_to_reverse_speed_mps"):
		force = -cfg.get_float(prefix + "brake_force") * -throttle
	elif throttle < 0.0:
		var rev: float = cfg.get_float(prefix + "reverse_speed")
		var engine: float = cfg.get_float(prefix + "engine_force")
		force = -maxf(engine * _taper(forward_speed + rev * -throttle * slope_mult, rev, cfg),
				minf(engine * _taper(forward_speed + rev * -throttle, rev, cfg), 0.0))
	else:
		force = -cfg.get_float(prefix + "brake_force") * clampf(forward_speed, -1.0, 1.0)
	if ice_zones > 0:
		force *= cfg.get_float("driving.ice_traction_mult")
		grip_mult *= cfg.get_float("driving.ice_grip_mult")
	state.apply_central_force(drive_forward * force * grounded_ratio)
	state.apply_torque(right * force * grounded_ratio * cfg.get_float("driving.pitch_transfer_height_m"))
	# Lateral grip: removes sideways speed at `grip` per second (lower while drifting).
	var oiled: bool = slip_left_s > 0.0
	slip_left_s = maxf(0.0, slip_left_s - state.step)
	if oiled:
		grip_mult *= cfg.get_float("driving.oil_grip_mult")
	var grip: float = cfg.get_float("driving.drift_grip" if drifting else "driving.lateral_grip") * grip_mult
	state.apply_central_force(-right * lateral_speed * grip * mass * grounded_ratio)
	# Steering: yaw-rate target scaled by speed, reversed when rolling backwards.
	var speed_factor: float = clampf(absf(forward_speed) / cfg.get_float("driving.turn_full_speed_mps"), 0.0, 1.0)
	var direction: float = 1.0 if forward_speed >= 0.0 else -1.0
	var target_yaw: float = -steer * deg_to_rad(cfg.get_float(prefix + "turn_speed")) * speed_factor * direction
	var up: Vector3 = basis.y
	var yaw_rate: float = state.angular_velocity.dot(up)
	var yaw_accel: float = (target_yaw - yaw_rate) * cfg.get_float("driving.yaw_response") \
			* (cfg.get_float("driving.oil_steer_mult") if oiled else 1.0)
	state.apply_torque(state.inverse_inertia_tensor.inverse() * (up * yaw_accel * grounded_ratio))


## -1..1 drive factor from the remaining speed error (band = taper * target).
static func _taper(error: float, target: float, cfg: TuningConfig) -> float:
	var band: float = maxf(0.01, target * cfg.get_float("driving.throttle_taper"))
	return clampf(error / band, -1.0, 1.0)
