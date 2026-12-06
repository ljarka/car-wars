## Bot world perception (T-018): LOS raycasts, pickup search, incoming missile / mortar threat
## detection, and drop-edge avoidance. Pure queries only — never mutates simulation state.
## Public (static): `has_los(car, foe)`, `nearest_pickup(car, combat, kind)`,
## `is_missile_locked(combat, slot)`, `active_mortar_threat(car, rings)`, `near_drop_edge(car)`.
class_name BotPerception
extends RefCounted

const WORLD_MASK: int = 1
const EDGE_PROBE_AHEAD_M: float = 5.5
const EDGE_PROBE_DROP_M: float = 4.5
const WALL_RAY_CENTER_M: float = 6.0
const WALL_RAY_SIDE_M: float = 7.5
const WALL_SIDE_RAD: float = 0.55  # ~31.5 deg
const WALL_BLOCKED_M: float = 2.2


static func has_los(car: ChassisPhysics, foe: ChassisPhysics) -> bool:
	if car == null or foe == null or not is_instance_valid(car) or not is_instance_valid(foe):
		return false
	var w: World3D = car.get_world_3d()
	if w == null or w.direct_space_state == null:
		return true
	var from: Vector3 = car.global_position + Vector3.UP * 0.9
	var to: Vector3 = foe.global_position + Vector3.UP * 0.9
	var q := PhysicsRayQueryParameters3D.create(from, to, WORLD_MASK, [car.get_rid(), foe.get_rid()])
	return w.direct_space_state.intersect_ray(q).is_empty()


static func nearest_pickup(car: ChassisPhysics, combat: CombatRig, kind: String = "") -> PickupPad:
	if car == null or combat == null or combat.pickups == null:
		return null
	var best: PickupPad = null
	var best_d2: float = INF
	var origin: Vector3 = car.global_position
	for pad: PickupPad in combat.pickups.pads:
		if not pad.available:
			continue
		if not kind.is_empty() and pad.kind != kind:
			continue
		var d2: float = origin.distance_squared_to(pad.global_position)
		if d2 < best_d2:
			best_d2 = d2
			best = pad
	return best


static func is_missile_locked(combat: CombatRig, slot: int) -> bool:
	if combat == null or combat.pool == null:
		return false
	return combat.pool.is_locked_on(slot)


static func active_mortar_threat(car: ChassisPhysics, rings: Array[Dictionary]) -> Vector3:
	if car == null or rings.is_empty():
		return Vector3.INF
	var danger_r: float = Tuning.get_float("weapons.sky_mortar_blast_radius_m") + 3.0
	var danger_r2: float = danger_r * danger_r
	var p: Vector3 = car.global_position
	for r: Dictionary in rings:
		var tp: Vector3 = r["pos"] as Vector3
		var dx: float = p.x - tp.x
		var dz: float = p.z - tp.z
		if dx * dx + dz * dz <= danger_r2:
			return tp
	return Vector3.INF


## Probes ground ahead of the car; returns true when driving forward would drop off a roof edge.
static func near_drop_edge(car: ChassisPhysics) -> bool:
	if car == null or not is_instance_valid(car):
		return false
	var w: World3D = car.get_world_3d()
	if w == null or w.direct_space_state == null:
		return false
	var fwd: Vector3 = -car.global_basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.01:
		return false
	var probe_top: Vector3 = car.global_position + fwd.normalized() * EDGE_PROBE_AHEAD_M + Vector3.UP * 1.2
	var probe_bot: Vector3 = probe_top - Vector3.UP * EDGE_PROBE_DROP_M
	var q := PhysicsRayQueryParameters3D.create(probe_top, probe_bot, WORLD_MASK, [car.get_rid()])
	return w.direct_space_state.intersect_ray(q).is_empty()


## 3-whisker forward wall feeler (center + ±27.5°): returns `{steer, slow, blocked}` so the bot
## steers smoothly around arena walls/pillars instead of driving into them and waiting for stuck.
static func wall_avoidance(car: ChassisPhysics) -> Dictionary:
	var out: Dictionary = {"steer": 0.0, "slow": 1.0, "blocked": false}
	if car == null or not is_instance_valid(car):
		return out
	var w: World3D = car.get_world_3d()
	if w == null or w.direct_space_state == null:
		return out
	var fwd: Vector3 = -car.global_basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.01:
		return out
	fwd = fwd.normalized()
	var origin: Vector3 = car.global_position + Vector3.UP * 1.05
	var ex: Array[RID] = [car.get_rid()]
	var d_c: float = _ray_dist(w.direct_space_state, origin, fwd, WALL_RAY_CENTER_M, ex)
	if d_c >= WALL_RAY_CENTER_M:
		return out  # open ahead (ramps, barn doors, straightaways): zero interference
	var d_l: float = _ray_dist(w.direct_space_state, origin, fwd.rotated(Vector3.UP, WALL_SIDE_RAD), WALL_RAY_SIDE_M, ex)
	var d_r: float = _ray_dist(w.direct_space_state, origin, fwd.rotated(Vector3.UP, -WALL_SIDE_RAD), WALL_RAY_SIDE_M, ex)
	if d_c < WALL_BLOCKED_M and d_l < 3.0 and d_r < 3.0:
		out["blocked"] = true
		out["steer"] = -1.0 if d_l > d_r else 1.0
		return out
	var push: float = clampf(1.0 - d_c / WALL_RAY_CENTER_M, 0.25, 1.0)
	out["steer"] = -push if d_l > d_r else push
	out["slow"] = clampf(d_c / WALL_RAY_CENTER_M, 0.45, 1.0)
	return out


static func _ray_dist(space: PhysicsDirectSpaceState3D, origin: Vector3, dir: Vector3,
		max_d: float, exclude: Array[RID]) -> float:
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * max_d, WORLD_MASK, exclude)
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty():
		return max_d
	var n: Vector3 = hit.get("normal", Vector3.UP) as Vector3
	if absf(n.y) >= 0.45:
		return max_d  # ignore ramps and drivable slopes; only avoid steep walls/pillars
	return origin.distance_to(hit["position"] as Vector3)
