## Builds JSON-friendly match state & tactical bearings for AI agents (`tests/ai_bridge/`).
extends RefCounted


static func build(sandbox: Sandbox, tick: int, paused: bool, events: Array[Dictionary],
		view_slot: int = -1) -> Dictionary:
	var cars_out: Array[Dictionary] = []
	for s: int in 2:
		cars_out.append(_car_dict(sandbox, s))
	var pickups_out: Array[Dictionary] = []
	if sandbox.combat != null and sandbox.combat.pickups != null:
		for pad: PickupPad in sandbox.combat.pickups.pads:
			pickups_out.append({
				"index": pad.pad_index,
				"kind": pad.kind,
				"available": pad.available,
				"pos": _vec3(pad.global_position),
			})
	var proj_out: Array[Dictionary] = []
	if sandbox.combat != null and sandbox.combat.pool != null:
		for e: Dictionary in sandbox.combat.pool.active_entries():
			proj_out.append({
				"id": int(e["id"]),
				"type": int(e["type"]),
				"owner": int(e["owner"]),
				"pos": _vec3(e["position"] as Vector3),
			})
	var audio_out: Dictionary = {}
	for ch: Node in sandbox.get_children():
		if ch is AudioDirector:
			var ad: AudioDirector = ch as AudioDirector
			audio_out = {
				"impacts": ad.impacts_played, "hits": ad.hits_played,
				"explosions": ad.explosions_played, "kos": ad.kos_played,
			}
			break
	var out: Dictionary = {
		"tick": tick,
		"sim_time_s": snappedf(float(tick) / 60.0, 0.001),
		"paused": paused,
		"time_scale": snappedf(Engine.time_scale, 0.01),
		"cars": cars_out,
		"pickups": pickups_out,
		"projectiles": proj_out,
		"audio": audio_out,
		"events": events,
	}
	if view_slot == 0 or view_slot == 1:
		out["tactical"] = _tactical(sandbox, view_slot)
	return out


static func _car_dict(sandbox: Sandbox, slot: int) -> Dictionary:
	var car: ChassisPhysics = sandbox.get_car(slot)
	var hull: DamageHull = sandbox.combat.hulls[slot]
	var lo: WeaponLoadout = sandbox.combat.loadouts[slot]
	var meter: BoostMeter = sandbox.boost_meter(slot)
	var fwd: Vector3 = (-car.global_basis.z).normalized()
	var inv_out: Array[Dictionary] = []
	for item: Dictionary in lo.inventory:
		var wid: int = int(item["id"])
		inv_out.append({
			"id": wid,
			"weapon": WeaponRegistry.weapon_ref(wid),
			"ammo": int(item["ammo"]),
		})
	return {
		"slot": slot,
		"vehicle_id": car.vehicle_id,
		"pos": _vec3(car.global_position),
		"forward": _vec3(fwd),
		"speed_mps": snappedf(car.linear_velocity.length(), 0.01),
		"hp": hull.hp,
		"max_hp": hull.max_hp,
		"alive": hull.hp > 0,
		"boost": snappedf(meter.value, 0.1),
		"boosting": meter.is_active(),
		"active_weapon": WeaponRegistry.weapon_ref(lo.standard_id),
		"active_ammo": -1 if lo.is_infinite_active() else lo.standard_ammo,
		"inventory": inv_out,
		"special_charges": lo.special_charges,
		"special_max": lo.special_max_charges,
	}


static func _tactical(sandbox: Sandbox, slot: int) -> Dictionary:
	var me: ChassisPhysics = sandbox.get_car(slot)
	var foe: ChassisPhysics = sandbox.get_car(1 - slot)
	var to_foe: Vector3 = foe.global_position - me.global_position
	var foe_bearing: float = _bearing_deg(me, foe.global_position)
	var out: Dictionary = {
		"slot": slot,
		"opponent_distance_m": snappedf(to_foe.length(), 0.1),
		"opponent_bearing_deg": snappedf(foe_bearing, 0.1),
		"opponent_in_front": absf(foe_bearing) <= 25.0,
	}
	for kind: String in ["crate", "repair", "special"]:
		out["nearest_" + kind] = _nearest_pickup(sandbox, me, kind)
	out["lidar_m"] = _lidar(me)
	return out


## 5-ray obstacle distances (m) on world/props/barriers layers (max 25 m).
static func _lidar(car: ChassisPhysics) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = car.get_world_3d().direct_space_state
	var origin: Vector3 = car.global_position + Vector3(0.0, 0.7, 0.0)
	var fwd: Vector3 = -car.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.0001 else Vector3.FORWARD
	var max_d: float = 25.0
	var mask: int = (1 << 0) | (1 << 2) | (1 << 7)  # world (1), props (3), barriers (8)
	var rays: Dictionary = {
		"front": 0.0, "front_left": 30.0, "front_right": -30.0, "left": 80.0, "right": -80.0,
	}
	var res: Dictionary = {}
	for k: String in rays:
		var dir: Vector3 = fwd.rotated(Vector3.UP, deg_to_rad(float(rays[k])))
		var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * max_d, mask, [car.get_rid()])
		var hit: Dictionary = space.intersect_ray(q)
		res[k] = snappedf(origin.distance_to(hit["position"] as Vector3), 0.1) if not hit.is_empty() else max_d
	return res


static func _nearest_pickup(sandbox: Sandbox, me: ChassisPhysics, kind: String) -> Dictionary:
	if sandbox.combat == null or sandbox.combat.pickups == null:
		return {}
	var best_d: float = INF
	var best_pad: PickupPad = null
	for pad: PickupPad in sandbox.combat.pickups.pads:
		if pad.kind == kind and pad.available:
			var d: float = me.global_position.distance_to(pad.global_position)
			if d < best_d:
				best_d = d
				best_pad = pad
	if best_pad == null:
		return {}
	return {
		"index": best_pad.pad_index,
		"pos": _vec3(best_pad.global_position),
		"distance_m": snappedf(best_d, 0.1),
		"bearing_deg": snappedf(_bearing_deg(me, best_pad.global_position), 0.1),
	}


## Signed horizontal bearing in degrees: 0 = dead ahead, + = right, - = left.
static func _bearing_deg(car: ChassisPhysics, target: Vector3) -> float:
	var flat: Vector3 = target - car.global_position
	flat.y = 0.0
	if flat.length_squared() < 0.0001:
		return 0.0
	var fwd: Vector3 = -car.global_basis.z
	fwd.y = 0.0
	var right: Vector3 = car.global_basis.x
	right.y = 0.0
	return rad_to_deg(atan2(flat.dot(right.normalized()), flat.dot(fwd.normalized())))


static func _vec3(v: Vector3) -> Array[float]:
	return [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]
