## Authoritative pooled projectile & mine simulation (ADR 0015, specs/game-design.md §6.1, T-010).
## Mines use `SimClock` timers (`arm_s`, `lifetime_s`), `mine_max_active` per player (oldest evicted),
## trigger radius check against alive cars, and register a snapshot writer for `SnapshotState.projectiles`.
## Public: `setup(cars, hulls)`, `teardown()`, `reset_round()`, `spawn_mine(owner_slot, pos) -> int`,
## `active_count(owner_slot := -1) -> int`, `active_entries() -> Array[Dictionary]`.
class_name ProjectilePool
extends Node

var _cars: Array[ChassisPhysics] = []
var _hulls: Array[DamageHull] = []
var _entries: Array[Dictionary] = []
var _next_id: int = 1
var _active: bool = false
var _auth: Node = null
var _writer_cb: Callable = Callable()


func setup(cars: Array[ChassisPhysics], hulls: Array[DamageHull], authority: Node = null) -> void:
	teardown()
	_auth = authority if authority != null else Authority
	_cars = cars
	_hulls = hulls
	_entries.clear()
	_next_id = 1
	_writer_cb = Callable(self, "_write_snapshot")
	_auth.register_snapshot_writer(_writer_cb)
	_active = true


func teardown() -> void:
	if not _active:
		return
	_active = false
	_entries.clear()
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
	var owned_indices: Array[int] = []
	for i: int in _entries.size():
		if int(_entries[i]["type"]) == WeaponRegistry.PROJ_MINE and int(_entries[i]["owner"]) == owner_slot:
			owned_indices.append(i)
	while owned_indices.size() >= cap:
		_entries.remove_at(owned_indices[0])
		owned_indices.remove_at(0)
		for k: int in owned_indices.size():
			owned_indices[k] -= 1
	if _entries.size() >= SnapshotState.MAX_PROJECTILES:
		_entries.remove_at(0)
	var pid: int = _next_id
	_next_id = (_next_id % 65535) + 1
	_entries.append({
		"id": pid,
		"type": WeaponRegistry.PROJ_MINE,
		"owner": owner_slot,
		"position": pos,
		"yaw": 0.0,
		"pitch": 0.0,
		"age_s": 0.0,
	})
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


func _physics_process(delta: float) -> void:
	if not _active or _auth == null or not _auth.is_authority or _entries.is_empty():
		return
	var arm_s: float = Tuning.get_float("weapons.mine_arm_s")
	var life_s: float = Tuning.get_float("weapons.mine_lifetime_s")
	var radius: float = Tuning.get_float("weapons.mine_trigger_radius_m")
	var r_sq: float = radius * radius
	var dmg: int = Tuning.get_int("weapons.mine_damage")
	var launch_mps: float = Tuning.get_float("weapons.mine_launch_impulse")
	var i: int = _entries.size() - 1
	while i >= 0:
		var e: Dictionary = _entries[i]
		var age: float = float(e["age_s"]) + delta
		e["age_s"] = age
		if age >= life_s:
			_entries.remove_at(i)
			i -= 1
			continue
		if age >= arm_s and _check_mine_trigger(e, r_sq, dmg, launch_mps):
			_entries.remove_at(i)
		i -= 1


func _check_mine_trigger(e: Dictionary, r_sq: float, dmg: int, launch_mps: float) -> bool:
	var mpos: Vector3 = e["position"] as Vector3
	for slot: int in _cars.size():
		var car: ChassisPhysics = _cars[slot]
		if car == null or not is_instance_valid(car):
			continue
		if slot < _hulls.size() and _hulls[slot] != null and not _hulls[slot].is_alive():
			continue
		if car.global_position.distance_squared_to(mpos) <= r_sq:
			if slot < _hulls.size() and _hulls[slot] != null:
				_hulls[slot].apply_damage(dmg, WeaponRegistry.weapon_ref(WeaponRegistry.MINE), mpos)
			car.apply_external_impulse(Vector3.UP * car.mass * launch_mps)
			return true
	return false


func _write_snapshot(state: SnapshotState) -> void:
	state.projectiles.clear()
	for e: Dictionary in _entries:
		var p := SnapshotState.Projectile.new()
		p.id = int(e["id"])
		p.type = int(e["type"])
		p.position = e["position"] as Vector3
		p.yaw = float(e["yaw"])
		p.pitch = float(e["pitch"])
		if not state.add_projectile(p):
			break
