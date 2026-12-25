## Authoritative pooled projectiles (ADR 0015, specs/game-design.md §6.1, T-010/T-011). Mines:
## `SimClock` arm/lifetime, trigger radius, `mine_max_active` per player (oldest evicted). Shells,
## missiles and rockets: entries flown each tick by their weapon's `step_projectile` (plug-in,
## `WeaponRegistry.weapon_for_projectile`) as swept queries (never bodies) using the helpers below.
## Snapshot writer: projectiles by `WeaponRegistry.projectile_priority` (cap 16) + the
## `MISSILE_LOCKED_WARNING` flag of every car a locked missile chases.
## Public: `rng` (match RNG), `setup(cars, hulls, authority, match_seed)`, `teardown()`,
## `reset_round()`, `spawn_mine(owner_slot, pos) -> int`, `spawn(type, owner, pos, vel, extra) -> int`,
## `active_count(owner_slot := -1)`, `active_entries()`, `car(slot)`, `is_alive(slot)`,
## `is_locked_on(slot)`, `aim_target(slot)`, `nearest_enemy(slot, current)`, `sweep(from, to, owner_slot) -> Dictionary`, `hit_car(...)`, `blast(...)`,
## `detonate(entry, pos)`.
class_name ProjectilePool
extends Node

const WORLD_PROPS_MASK: int = 1 | 4  # world | props
const AIM_HEIGHT_M: float = 0.4

var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _cars: Array[ChassisPhysics] = []
var _hulls: Array[DamageHull] = []
var _entries: Array[Dictionary] = []
var _movers: Dictionary = {}  # proj type -> WeaponBase
var _next_id: int = 1
var _active: bool = false
var _auth: Node = null
var _writer_cb: Callable = Callable()


func setup(cars: Array[ChassisPhysics], hulls: Array[DamageHull], authority: Node = null,
		match_seed: int = 1337) -> void:
	teardown()
	_auth = authority if authority != null else Authority
	_cars = cars
	_hulls = hulls
	_entries.clear()
	_next_id = 1
	rng.seed = match_seed
	_writer_cb = Callable(self, "_write_snapshot")
	_auth.register_snapshot_writer(_writer_cb)
	_active = true


func teardown() -> void:
	if not _active:
		return
	_active = false
	_entries.clear()
	_movers.clear()
	if _auth != null and is_instance_valid(_auth) and _writer_cb.is_valid():
		_auth.unregister_snapshot_writer(_writer_cb)
	_auth = null


func _exit_tree() -> void:
	teardown()


func reset_round() -> void:
	if _auth == null or not _auth.require(&"spawn_mine"):
		return
	_entries.clear()


func spawn_mine(owner_slot: int, pos: Vector3) -> int:
	if _auth == null or not _auth.require(&"spawn_mine"):
		return 0
	var cap: int = Tuning.get_int("weapons.mine_max_active")
	var owned: Array[Dictionary] = []
	for e: Dictionary in _entries:
		if int(e["type"]) == WeaponRegistry.PROJ_MINE and int(e["owner"]) == owner_slot:
			owned.append(e)
	while owned.size() >= cap:
		_entries.erase(owned.pop_front())
	return spawn(WeaponRegistry.PROJ_MINE, owner_slot, pos, Vector3.ZERO)


## Any projectile type; `extra` keys are merged into the entry (e.g. `target`, `locked`, `land`).
func spawn(type: int, owner_slot: int, pos: Vector3, vel: Vector3, extra: Dictionary = {}) -> int:
	if _auth == null or not _auth.require(&"spawn_projectile"):
		return 0
	var pid: int = _next_id
	_next_id = (_next_id % 65535) + 1
	var e: Dictionary = {"id": pid, "type": type, "owner": owner_slot, "position": pos,
		"vel": vel, "yaw": 0.0, "pitch": 0.0, "age_s": 0.0, "target": -1, "locked": false}
	e.merge(extra, true)
	orient(e)
	_entries.append(e)
	return pid


func active_count(owner_slot: int = -1) -> int:
	if owner_slot < 0:
		return _entries.size()
	var n: int = 0
	for e: Dictionary in _entries:
		if int(e["owner"]) == owner_slot:
			n += 1
	return n


func active_entries() -> Array[Dictionary]:
	return _entries


func car(slot: int) -> ChassisPhysics:
	if slot < 0 or slot >= _cars.size() or not is_instance_valid(_cars[slot]):
		return null
	return _cars[slot]


func is_alive(slot: int) -> bool:
	if car(slot) == null:
		return false
	return slot >= _hulls.size() or _hulls[slot] == null or _hulls[slot].is_alive()


## The enemy slot `slot` aims at (`Teams.aim_target`).
func aim_target(slot: int) -> int:
	return Teams.aim_target(slot, _cars, _hulls)


## The enemy a bot in `slot` should drive after (`Teams.nearest_enemy`).
func nearest_enemy(slot: int, current: int) -> int:
	return Teams.nearest_enemy(slot, _cars, _hulls, current)


func is_locked_on(slot: int) -> bool:
	for e: Dictionary in _entries:
		if int(e["type"]) == WeaponRegistry.PROJ_MISSILE and bool(e["locked"]) \
				and int(e["target"]) == slot:
			return true
	return false


## Swept query `from -> to`: world/props ray first, then a proximity fuse
## (`weapons.projectile_fuse_m`) around every live car except `owner_slot` and its allies along the clear part.
## Returns `{"hit": bool, "pos": Vector3, "car": int}` (`car` = -1 for world / no hit).
func sweep(from: Vector3, to: Vector3, owner_slot: int) -> Dictionary:
	var end: Vector3 = to
	var out: Dictionary = {"hit": false, "pos": to, "car": -1}
	var c0: ChassisPhysics = car(0)
	if c0 != null and from.distance_squared_to(to) > 1e-8:
		var q := PhysicsRayQueryParameters3D.create(from, to, WORLD_PROPS_MASK)
		var hit: Dictionary = c0.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			end = hit["position"] as Vector3
			var col: Object = hit.get("collider")
			if col != null and col.has_method(&"apply_prop_damage"):
				col.call(&"apply_prop_damage", 35, "projectile")
			out = {"hit": true, "pos": end, "car": -1}
	var fuse: float = Tuning.get_float("weapons.projectile_fuse_m")
	var best: float = INF
	for slot: int in _cars.size():
		if slot == owner_slot or not is_alive(slot) or Teams.are_allies(owner_slot, slot, _cars.size()):
			continue
		var center: Vector3 = _cars[slot].global_position + Vector3.UP * AIM_HEIGHT_M
		var p: Vector3 = Geometry3D.get_closest_point_to_segment(center, from, end)
		var d: float = from.distance_to(p)
		if p.distance_to(center) <= fuse and d < best:
			best = d
			out = {"hit": true, "pos": p, "car": slot}
	return out


## Damage via `DamageHull` (Authority-guarded) + knockback `dv` (m/s) via the chassis API.
func hit_car(slot: int, dmg: int, source: String, pos: Vector3, dv: Vector3) -> void:
	var c: ChassisPhysics = car(slot)
	if c == null:
		return
	if slot < _hulls.size() and _hulls[slot] != null:
		_hulls[slot].apply_damage(dmg, source, pos)
	if dv.length_squared() > 0.0:
		c.apply_external_impulse(dv * c.mass)


## Area blast: every live car within `radius_m` (horizontal) takes `dmg` and an upward `up_mps`,
## except allies of `owner_slot` (T-059).
func blast(pos: Vector3, radius_m: float, dmg: int, source: String, up_mps: float,
		owner_slot: int = -1) -> void:
	for slot: int in _cars.size():
		if is_alive(slot) and not Teams.are_allies(owner_slot, slot, _cars.size()) and MortarMath.is_hit(pos, _cars[slot].global_position, radius_m) \
				and absf(_cars[slot].global_position.y - pos.y) < radius_m + 2.0:
			hit_car(slot, dmg, source, pos, Vector3.UP * up_mps)
	for node: Node in get_tree().get_nodes_in_group(&"destructible_props"):
		var prop: Node3D = node as Node3D
		if prop != null and prop.has_method(&"apply_prop_damage") \
				and prop.global_position.distance_to(pos) <= radius_m:
			prop.call(&"apply_prop_damage", dmg, source)


## Announces the detonation; Hosts/Guests present the explosion from this event (`OrdnanceFx`).
func detonate(e: Dictionary, pos: Vector3) -> void:
	e["position"] = pos
	_auth.emit(&"projectile_exploded", {
		"owner_slot": int(e["owner"]), "proj_id": int(e["id"]), "type": int(e["type"]), "pos": pos,
	})


## Snapshot yaw/pitch from the entry's velocity (forward = -Z).
static func orient(e: Dictionary) -> void:
	var v: Vector3 = e["vel"] as Vector3
	if v.length_squared() < 1e-6:
		return
	e["yaw"] = atan2(-v.x, -v.z)
	e["pitch"] = atan2(v.y, Vector2(v.x, v.z).length())


func _physics_process(delta: float) -> void:
	if not _active or _auth == null or not _auth.is_authority or _entries.is_empty():
		return
	var i: int = _entries.size() - 1
	while i >= 0:
		var e: Dictionary = _entries[i]
		var done: bool = false
		if int(e["type"]) == WeaponRegistry.PROJ_MINE:
			done = _step_mine(e, delta)
		else:
			var mover: WeaponBase = _mover(int(e["type"]))
			done = mover == null or mover.step_projectile(e, delta, self)
			orient(e)
		if done and i < _entries.size() and _entries[i] == e:
			_entries.remove_at(i)
		i -= 1


func _mover(type: int) -> WeaponBase:
	if not _movers.has(type):
		_movers[type] = WeaponRegistry.create(WeaponRegistry.weapon_for_projectile(type))
	return _movers[type] as WeaponBase


func _step_mine(e: Dictionary, delta: float) -> bool:
	var age: float = float(e["age_s"]) + delta
	e["age_s"] = age
	if age >= Tuning.get_float("weapons.mine_lifetime_s"):
		return true
	if age < Tuning.get_float("weapons.mine_arm_s"):
		return false
	var mpos: Vector3 = e["position"] as Vector3
	var radius: float = Tuning.get_float("weapons.mine_trigger_radius_m")
	var owner_slot: int = int(e["owner"])
	for slot: int in _cars.size():
		if slot == owner_slot or not is_alive(slot) or Teams.are_allies(owner_slot, slot, _cars.size()):
			continue
		if _cars[slot].global_position.distance_squared_to(mpos) <= radius * radius:
			hit_car(slot, Tuning.get_int("weapons.mine_damage"),
					WeaponRegistry.weapon_ref(WeaponRegistry.MINE), mpos,
					Vector3.UP * Tuning.get_float("weapons.mine_launch_impulse"))
			detonate(e, mpos)
			return true
	return false


func _write_snapshot(state: SnapshotState) -> void:
	state.projectiles.clear()
	var order: Array[Dictionary] = _entries.duplicate()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return WeaponRegistry.projectile_priority(int(a["type"])) \
				< WeaponRegistry.projectile_priority(int(b["type"])))
	for e: Dictionary in order:
		var p := SnapshotState.Projectile.new()
		p.id = int(e["id"])
		p.type = int(e["type"])
		p.position = e["position"] as Vector3
		p.yaw = float(e["yaw"])
		p.pitch = float(e["pitch"])
		if not state.add_projectile(p):
			break
	for slot: int in mini(_cars.size(), state.cars.size()):
		state.set_flag(slot, SnapshotState.Flag.MISSILE_LOCKED_WARNING, is_locked_on(slot))
