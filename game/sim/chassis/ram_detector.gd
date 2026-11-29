## Car-to-car ram detection (ADR 0002 item 5, specs/game-design.md §4.1). Contacts seen in
## `_integrate_forces` were resolved by the previous step, so closing speed uses each car's
## velocity cached at the **start of that previous tick** (before the solver changed it).
## Damage: `(closing - ram_min_closing_mps) * ram_damage_per_mps`, scaled by the mass ratio
## (heavier car takes less), capped at `ram_damage_max`; per-pair cooldown on SimClock.
## Public: `cache_tick_start(velocity)`, `pre_contact_velocity`, `detect(state, body, cfg, now_s)
## -> Array[Dictionary]` ({other, closing_speed, dmg}).
class_name RamDetector
extends RefCounted

## Velocity at the start of the previous tick (pre-solve for contacts reported now).
var pre_contact_velocity: Vector3 = Vector3.ZERO
var _tick_start_velocity: Vector3 = Vector3.ZERO
var _last_hit_s: Dictionary = {}


## Call at the start of every physics tick (from `_physics_process`).
func cache_tick_start(velocity: Vector3) -> void:
	pre_contact_velocity = _tick_start_velocity
	_tick_start_velocity = velocity


func detect(state: PhysicsDirectBodyState3D, body: RigidBody3D, cfg: TuningConfig,
		now_s: float) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	var seen: Dictionary = {}
	for i: int in state.get_contact_count():
		var other: Object = state.get_contact_collider_object(i)
		if other == null or other == body or seen.has(other) or not other.has_method("ram_pre_contact_velocity"):
			continue
		seen[other] = true
		var other_body: RigidBody3D = other as RigidBody3D
		var id: int = other_body.get_instance_id()
		if _last_hit_s.has(id) and now_s - float(_last_hit_s[id]) < cfg.get_float("driving.ram_cooldown_s"):
			continue
		var to_other: Vector3 = (other_body.global_position - body.global_position).normalized()
		var other_velocity: Vector3 = other_body.call("ram_pre_contact_velocity")
		var closing: float = (pre_contact_velocity - other_velocity).dot(to_other)
		var threshold: float = cfg.get_float("driving.ram_min_closing_mps")
		if closing <= threshold:
			continue
		_last_hit_s[id] = now_s
		var ratio: float = clampf(other_body.mass / body.mass, 0.5, 2.0)
		var dmg: float = minf((closing - threshold) * cfg.get_float("driving.ram_damage_per_mps") * ratio,
				cfg.get_float("driving.ram_damage_max"))
		events.append({"other": other_body, "closing_speed": closing, "dmg": dmg})
	return events
