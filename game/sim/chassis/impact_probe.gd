## Cosmetic impact detection for `ChassisPhysics` (walls, pillars, cars): a predictive ray along the
## velocity (look-ahead `IMPACT_LEAD_REAL_S` real time, so the SFX lands on the visual impact
## frame) plus the contact delta-v of the tick. Rate-limited by `IMPACT_COOLDOWN_S` of sim time.
## Public: `detect(state, body, pre_contact_velocity, now_s, half_length_m) -> float`
## (impact speed in m/s, 0 = none).
class_name ImpactProbe
extends RefCounted

const MIN_DV_MPS: float = 2.2
const COOLDOWN_S: float = 0.22
## Real-time audio look-ahead (s) to cancel Android's audio output buffer latency on impacts.
const LEAD_REAL_S: float = 0.10
const MASK_WORLD_VEHICLES_BARRIERS: int = 1 | 2 | 128

var _last_impact_s: float = -10.0


func detect(state: PhysicsDirectBodyState3D, body: RigidBody3D, pre_contact_velocity: Vector3,
		now_s: float, half_length_m: float) -> float:
	if now_s - _last_impact_s < COOLDOWN_S:
		return 0.0
	var vel: Vector3 = state.linear_velocity
	var speed: float = vel.length()
	if speed >= MIN_DV_MPS:
		var dir: Vector3 = vel / speed
		var lead: float = speed * LEAD_REAL_S * maxf(Engine.time_scale, 0.1)
		var from: Vector3 = state.transform.origin
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * (half_length_m + lead),
				MASK_WORLD_VEHICLES_BARRIERS, [body.get_rid()])
		var hit: Dictionary = state.get_space_state().intersect_ray(q)
		if not hit.is_empty():
			var hn: Vector3 = hit["normal"]
			var closing: float = -vel.dot(hn)
			if hn.y < Suspension.MIN_GROUND_NORMAL_Y and closing >= MIN_DV_MPS:
				_last_impact_s = now_s
				return closing
	var count: int = state.get_contact_count()
	if count <= 0:
		return 0.0
	var dv: Vector3 = pre_contact_velocity - state.linear_velocity
	var max_impact: float = 0.0
	for i: int in count:
		var n: Vector3 = state.get_contact_local_normal(i)
		var closing: float = -pre_contact_velocity.dot(n)
		max_impact = maxf(max_impact, maxf(absf(dv.dot(n)), closing))
	if max_impact >= MIN_DV_MPS:
		_last_impact_s = now_s
		return max_impact
	return 0.0
