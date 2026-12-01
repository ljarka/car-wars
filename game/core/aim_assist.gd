## Pure aim-assist cone math (specs/game-design.md §6.1, T-010): ballistic (`±15°`, `45 m`, LOS)
## and homing (`±45°`) cones. Zero scene-tree dependencies (ADR 0008 core purity).
## Public (static): `in_cone`, `aim_direction`, `ballistic_direction`, `homing_locked`.
class_name AimAssist
extends RefCounted


## True when `target_pos` is within `max_range_m` and inside the `±max_angle_deg` cone around `forward`.
static func in_cone(origin: Vector3, forward: Vector3, target_pos: Vector3,
		max_angle_deg: float, max_range_m: float) -> bool:
	var to_target: Vector3 = target_pos - origin
	var dist_sq: float = to_target.length_squared()
	if dist_sq <= 1e-6 or dist_sq > max_range_m * max_range_m:
		return false
	var fwd: Vector3 = forward.normalized()
	if fwd.length_squared() <= 1e-6:
		return false
	var dir: Vector3 = to_target / sqrt(dist_sq)
	var cos_limit: float = cos(deg_to_rad(clampf(max_angle_deg, 0.0, 180.0)))
	return fwd.dot(dir) >= cos_limit


## Returns the assisted aim direction toward `target_pos` when inside the cone with clear LOS;
## otherwise returns normalized `forward`.
static func aim_direction(origin: Vector3, forward: Vector3, target_pos: Vector3,
		max_angle_deg: float, max_range_m: float, has_los: bool = true) -> Vector3:
	var fwd: Vector3 = forward.normalized()
	if has_los and in_cone(origin, fwd, target_pos, max_angle_deg, max_range_m):
		return (target_pos - origin).normalized()
	return fwd


## Ballistic cone helper using `weapons.aim_ballistic_deg` and `weapons.aim_ballistic_range_m`.
static func ballistic_direction(origin: Vector3, forward: Vector3, target_pos: Vector3,
		cfg: TuningConfig, has_los: bool = true) -> Vector3:
	return aim_direction(origin, forward, target_pos,
			cfg.get_float("weapons.aim_ballistic_deg"),
			cfg.get_float("weapons.aim_ballistic_range_m"), has_los)


## Homing lock helper using `weapons.aim_homing_deg` and `weapons.aim_ballistic_range_m`.
static func homing_locked(origin: Vector3, forward: Vector3, target_pos: Vector3,
		cfg: TuningConfig, has_los: bool = true) -> bool:
	return has_los and in_cone(origin, forward, target_pos,
			cfg.get_float("weapons.aim_homing_deg"),
			cfg.get_float("weapons.aim_ballistic_range_m"))
