## Pure Sky Mortar maths (specs/game-design.md §6.1, T-011): lead prediction from the target's
## horizontal velocity, uniform-area scatter in a disc (match RNG), the shell's parabolic path and
## the blast hit test. No hard-coded hit probability: the ~70 % design target emerges from
## `scatter_m` vs `blast_radius_m` and is checked statistically (`tests/unit/test_mortar_math.gd`).
## Zero scene-tree dependencies (ADR 0008 core purity).
## Public (static): `predict(target_pos, target_vel, flight_s)`, `scatter(rng, radius_m)`,
## `aim_point(target_pos, target_vel, flight_s, scatter_m, rng)`,
## `shell_position(origin, land, apex_m, t_s, flight_s)`, `is_hit(land, target_pos, radius_m)`.
class_name MortarMath
extends RefCounted


## Where a target keeping its current horizontal velocity will be after `flight_s`.
static func predict(target_pos: Vector3, target_vel: Vector3, flight_s: float) -> Vector3:
	var flat_vel: Vector3 = Vector3(target_vel.x, 0.0, target_vel.z)
	return target_pos + flat_vel * maxf(0.0, flight_s)


## Uniform random point in a horizontal disc of `radius_m` (uniform by area, not by radius).
static func scatter(rng: RandomNumberGenerator, radius_m: float) -> Vector3:
	if radius_m <= 0.0:
		return Vector3.ZERO
	var r: float = radius_m * sqrt(rng.randf())
	var a: float = rng.randf() * TAU
	return Vector3(cos(a) * r, 0.0, sin(a) * r)


## Landing point: predicted position + scatter.
static func aim_point(target_pos: Vector3, target_vel: Vector3, flight_s: float,
		scatter_m: float, rng: RandomNumberGenerator) -> Vector3:
	return predict(target_pos, target_vel, flight_s) + scatter(rng, scatter_m)


## Shell position `t_s` after launch: horizontal lerp `origin -> land` plus a parabola peaking
## about `apex_m` above the launch/landing line at mid-flight.
static func shell_position(origin: Vector3, land: Vector3, apex_m: float, t_s: float,
		flight_s: float) -> Vector3:
	var s: float = clampf(t_s / maxf(flight_s, 0.001), 0.0, 1.0)
	var p: Vector3 = origin.lerp(land, s)
	p.y += 4.0 * apex_m * s * (1.0 - s)
	return p


## Horizontal blast check (cars are low; height differences on flat ground are irrelevant).
static func is_hit(land: Vector3, target_pos: Vector3, radius_m: float) -> bool:
	var d: Vector2 = Vector2(land.x - target_pos.x, land.z - target_pos.z)
	return d.length_squared() <= radius_m * radius_m
