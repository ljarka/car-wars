## Bot world perception (T-018): LOS raycasts, pickup search, incoming missile / mortar threat
## detection, and drop-edge avoidance. Pure queries only — never mutates simulation state.
## Public (static): `has_los(car, foe)`, `nearest_pickup(car, combat, kind)`,
## `is_missile_locked(combat, slot)`, `active_mortar_threat(car, rings)`, `near_drop_edge(car)`,
## `wall_avoidance(car)` (walls via world feelers, barrels/pumps/guardrails via a props-layer sweep).
class_name BotPerception
extends RefCounted

const WORLD_MASK: int = 1
const EDGE_PROBE_AHEAD_M: float = 5.5
const EDGE_PROBE_DROP_M: float = 4.5
const WALL_RAY_CENTER_M: float = 6.0
const WALL_RAY_SIDE_M: float = 7.5
const WALL_SIDE_RAD: float = 0.55  # ~31.5 deg
const WALL_BLOCKED_M: float = 2.8
const PROPS_MASK: int = 4  # DestructibleProp.LAYER_PROPS: barrels, gas pumps, guardrails
const PROP_LOOKAHEAD_S: float = 0.9  # sweep length = speed * this, clamped 9-22 m
const PROP_HALF_WIDTH_M: float = 1.8  # car half-width + margin (barrels detonate on any touch)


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


## True when `goal` is on roughly the same level and two car-width-apart world rays reach it.
static func clear_drive(car: ChassisPhysics, goal: Vector3) -> bool:
	var dy: float = goal.y - car.global_position.y
	if dy > WaypointPath.SAME_LEVEL_ABOVE_M or dy < -WaypointPath.SAME_LEVEL_BELOW_M:
		return false
	var space: PhysicsDirectSpaceState3D = car.get_world_3d().direct_space_state
	var flat: Vector3 = Vector3(goal.x - car.global_position.x, 0.0, goal.z - car.global_position.z)
	if flat.length_squared() < 1.0:
		return true
	var side: Vector3 = flat.normalized().cross(Vector3.UP) * 1.1
	for off: Vector3 in [side, -side]:
		var a: Vector3 = car.global_position + off + Vector3.UP * 0.9
		var q := PhysicsRayQueryParameters3D.create(a, a + flat, WORLD_MASK, [car.get_rid()])
		if not space.intersect_ray(q).is_empty():
			return false
	return true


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
	var origin: Vector3 = car.global_position + Vector3.UP * 0.15
	var ex: Array[RID] = [car.get_rid()]
	var d_c: float = _ray_dist(w.direct_space_state, origin, fwd, WALL_RAY_CENTER_M, ex)
	var prop: Dictionary = _prop_avoidance(car, w.direct_space_state, fwd, ex)
	if d_c >= WALL_RAY_CENTER_M:
		return prop  # no wall: dodge barrels only
	var d_l: float = _ray_dist(w.direct_space_state, origin, fwd.rotated(Vector3.UP, WALL_SIDE_RAD), WALL_RAY_SIDE_M, ex)
	var d_r: float = _ray_dist(w.direct_space_state, origin, fwd.rotated(Vector3.UP, -WALL_SIDE_RAD), WALL_RAY_SIDE_M, ex)
	if d_c < WALL_BLOCKED_M and ((d_l < 3.5 and d_r < 3.5) or car.forward_speed() < 2.5):
		out["blocked"] = true
		out["steer"] = -1.0 if d_l > d_r else 1.0
		return out
	if absf(float(prop["steer"])) > 0.0 and d_c > WALL_BLOCKED_M * 2.0:
		return prop  # barrel ahead is the nearer danger: a touch detonates it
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


## Sweeps a car-wide box ahead on the props layer (barrels, gas pumps, guardrails are invisible
## to the world-mask wall feelers) and steers to the side away from the first prop it would hit.
static func _prop_avoidance(car: ChassisPhysics, space: PhysicsDirectSpaceState3D, fwd: Vector3,
		ex: Array[RID]) -> Dictionary:
	var out: Dictionary = {"steer": 0.0, "slow": 1.0, "blocked": false}
	var box := BoxShape3D.new()
	box.size = Vector3(PROP_HALF_WIDTH_M * 2.0, 1.0, 1.0)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.collision_mask = PROPS_MASK
	q.exclude = ex
	var start := Transform3D(Basis.looking_at(fwd, Vector3.UP), car.global_position - Vector3.UP * 0.2)
	q.transform = start
	var look: float = clampf(car.linear_velocity.length() * PROP_LOOKAHEAD_S, 9.0, 22.0)
	q.motion = fwd * look
	var frac: PackedFloat32Array = space.cast_motion(q)
	if frac.size() < 2 or frac[1] >= 1.0:
		return out
	q.transform = start.translated(fwd * look * frac[1])
	q.motion = Vector3.ZERO
	var info: Dictionary = space.get_rest_info(q)
	if info.is_empty():
		return out
	var hit_obj: Object = instance_from_id(int(info.get("collider_id", 0)))
	if not (hit_obj is DestructibleProp):
		return out  # ignore harmless hay bales & guardrails; only swerve around explosive barrels/pumps
	var to_prop: Vector3 = (info["point"] as Vector3) - car.global_position
	var side: float = fwd.cross(to_prop).y  # > 0: prop on the left
	var push: float = clampf(1.25 - frac[1], 0.6, 1.0)
	out["steer"] = push if side > 0.0 else -push  # no slow-down: braking made bots sitting ducks
	return out
