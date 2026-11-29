## Auto-righting (specs/game-design.md §4.1): tilted past `auto_right_angle_deg` for
## `auto_right_delay_s` of simulation time -> a PD torque rolls the car back onto its wheels
## until the tilt is below `auto_right_done_deg`. Continuous torque (time-scale safe).
## Public: `update(state, cfg, sim_delta) -> void`, `active`, `tilt_deg`.
class_name AutoRighting
extends RefCounted

var active: bool = false
var tilt_deg: float = 0.0
var _tilted_for_s: float = 0.0


func update(state: PhysicsDirectBodyState3D, cfg: TuningConfig, sim_delta: float) -> void:
	var basis: Basis = state.transform.basis
	var up: Vector3 = basis.y
	tilt_deg = rad_to_deg(acos(clampf(up.dot(Vector3.UP), -1.0, 1.0)))
	if active:
		if tilt_deg < cfg.get_float("driving.auto_right_done_deg"):
			active = false
			_tilted_for_s = 0.0
	elif tilt_deg > cfg.get_float("driving.auto_right_angle_deg"):
		_tilted_for_s += sim_delta
		active = _tilted_for_s > cfg.get_float("driving.auto_right_delay_s")
	else:
		_tilted_for_s = 0.0
	if not active:
		return
	var axis: Vector3 = up.cross(Vector3.UP)
	if axis.length() < 0.05:  # fully upside down: roll around the car's forward axis
		axis = -basis.z
	axis = axis.normalized()
	var angle: float = deg_to_rad(tilt_deg)
	var accel: Vector3 = axis * angle * cfg.get_float("driving.auto_right_torque") \
			- state.angular_velocity * cfg.get_float("driving.auto_right_damping")
	state.apply_torque(state.inverse_inertia_tensor.inverse() * accel)
