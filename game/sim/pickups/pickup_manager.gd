## Authoritative arena pickup controller + Guest bitmask reader (ADR 0015, T-010).
## Resolves `?` Crate, Repair Kit, Boost Pad and Golden Special Crate (`GoldenSpecialCrate`, T-013:
## first spawn delay, refills Slot 2) and Drone Crate (`DroneCrate`, T-053: hover drone mode)
## overlaps only on the authority using a seeded RNG, writes `SnapshotState.active_pickups_mask`
## (+ `Flag.DRONE` per car), and hides/shows pad visuals on the Guest.
## Public: `pads`, `setup(cars, hulls, loadouts, meters, seed)`, `teardown()`, `add_pad(kind, pos)`,
## `consume_pickup(pad_index, slot) -> bool`, `reset_round()`, `drone` (`DroneCrate`).
class_name PickupManager
extends Node3D

var pads: Array[PickupPad] = []
var drone: DroneCrate = DroneCrate.new()

var _cars: Array[ChassisPhysics] = []
var _hulls: Array[DamageHull] = []
var _loadouts: Array[WeaponLoadout] = []
var _meters: Array[BoostMeter] = []
var _respawn_left_s: PackedFloat32Array = PackedFloat32Array()
var _boost_cd: Dictionary = {}  # "pad:slot" -> float remaining s
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _active: bool = false
var _auth: Node = null
var _writer_cb: Callable = Callable()
var _reader_cb: Callable = Callable()


func setup(cars: Array[ChassisPhysics], hulls: Array[DamageHull], loadouts: Array[WeaponLoadout],
		meters: Array[BoostMeter], match_seed: int = 1337, authority: Node = null) -> void:
	teardown()
	_auth = authority if authority != null else Authority
	_cars = cars
	_hulls = hulls
	_loadouts = loadouts
	_meters = meters
	_rng.seed = match_seed
	_boost_cd.clear()
	drone.setup(cars.size())
	_respawn_left_s.resize(pads.size())
	_reset_pads()
	_writer_cb = Callable(self, "_write_snapshot")
	_reader_cb = Callable(self, "_read_snapshot")
	_auth.register_snapshot_writer(_writer_cb)
	_auth.register_snapshot_reader(_reader_cb)
	_active = true


func teardown() -> void:
	if not _active:
		return
	_active = false
	if _auth != null and is_instance_valid(_auth):
		if _writer_cb.is_valid():
			_auth.unregister_snapshot_writer(_writer_cb)
		if _reader_cb.is_valid():
			_auth.unregister_snapshot_reader(_reader_cb)
	_auth = null


func _exit_tree() -> void:
	teardown()


func add_pad(kind: String, pos: Vector3) -> PickupPad:
	var pad := PickupPad.new()
	var idx: int = pads.size()
	pad.configure(idx, kind)
	pad.position = pos
	add_child(pad)
	pads.append(pad)
	_respawn_left_s.append(0.0)
	return pad


func reset_round() -> void:
	if _auth == null or not _auth.require(&"consume_pickup"):
		return
	_boost_cd.clear()
	drone.reset_round(_cars)
	_reset_pads()


## Round start: every pad up, except Golden Special Crates (first spawn delay).
func _reset_pads() -> void:
	for i: int in pads.size():
		var golden: bool = pads[i].kind == GoldenSpecialCrate.KIND
		_respawn_left_s[i] = GoldenSpecialCrate.first_spawn_s() if golden else 0.0
		pads[i].set_available(not golden or _respawn_left_s[i] <= 0.0)


func consume_pickup(pad_index: int, slot: int) -> bool:
	if _auth == null or not _auth.require(&"consume_pickup"):
		return false
	if pad_index < 0 or pad_index >= pads.size() or slot < 0 or slot >= _cars.size():
		return false
	var pad: PickupPad = pads[pad_index]
	if not pad.available:
		return false
	var weapon_id: int = WeaponRegistry.NONE
	match pad.kind:
		"crate":
			var ids: PackedInt32Array = WeaponRegistry.crate_ids()
			if ids.is_empty():
				return false
			weapon_id = ids[_rng.randi_range(0, ids.size() - 1)]
			if slot < _loadouts.size() and _loadouts[slot] != null:
				_loadouts[slot].equip_standard(weapon_id)
			pad.set_available(false)
			_respawn_left_s[pad_index] = Tuning.get_float("match.crate_respawn_s")
		"repair":
			if slot >= _hulls.size() or _hulls[slot] == null:
				return false
			if _hulls[slot].heal(Tuning.get_int("match.repair_heal_hp")) <= 0:
				return false  # full HP: do not consume (§6.2)
			pad.set_available(false)
			_respawn_left_s[pad_index] = Tuning.get_float("match.repair_respawn_s")
		"boost":
			var key: String = "%d:%d" % [pad_index, slot]
			if float(_boost_cd.get(key, 0.0)) > 0.0:
				return false
			_boost_cd[key] = Tuning.get_float("match.boost_pad_cooldown_s")
			if slot < _meters.size() and _meters[slot] != null:
				_meters[slot].add_pad()
			var car: ChassisPhysics = _cars[slot]
			if car != null and is_instance_valid(car):
				var kick: float = Tuning.get_float("match.boost_pad_kick_mps")
				car.apply_external_impulse((-car.global_basis.z).normalized() * car.mass * kick)
		GoldenSpecialCrate.KIND:
			if slot >= _loadouts.size() or not GoldenSpecialCrate.apply(_loadouts[slot]):
				return false
			pad.set_available(false)
			_respawn_left_s[pad_index] = GoldenSpecialCrate.respawn_s()
		DroneCrate.KIND:
			if not drone.apply(_cars[slot], slot):
				return false
			pad.set_available(false)
			_respawn_left_s[pad_index] = DroneCrate.respawn_s()
		_:
			return false
	_auth.emit(&"pickup_collected", {
		"player_slot": slot, "pad_index": pad_index, "kind": pad.kind, "weapon_id": weapon_id,
	})
	return true


func _physics_process(delta: float) -> void:
	if not _active or _auth == null or not _auth.is_authority:
		return
	var expired: Array[String] = []
	for key: Variant in _boost_cd:
		var left: float = float(_boost_cd[key]) - delta
		if left <= 0.0:
			expired.append(str(key))
		else:
			_boost_cd[key] = left
	for key: String in expired:
		_boost_cd.erase(key)
	drone.tick(_cars, delta)
	for i: int in pads.size():
		if not pads[i].available:
			_respawn_left_s[i] = maxf(0.0, _respawn_left_s[i] - delta)
			if _respawn_left_s[i] <= 0.0:
				pads[i].set_available(true)
			continue
		if pads[i].area == null:
			continue
		for body: Node3D in pads[i].area.get_overlapping_bodies():
			var slot: int = _cars.find(body as ChassisPhysics)
			if slot >= 0 and consume_pickup(i, slot):
				break


func _write_snapshot(state: SnapshotState) -> void:
	var mask: int = 0
	for i: int in mini(pads.size(), 32):
		if pads[i].available:
			mask |= 1 << i
	state.active_pickups_mask = mask
	drone.write_snapshot(state, _cars)


func _read_snapshot(_playout: SnapshotState, newest: SnapshotState) -> void:
	if not _active or newest == null or (_auth != null and _auth.is_authority):
		return
	drone.read_snapshot(newest, _cars)
	var mask: int = newest.active_pickups_mask
	for i: int in mini(pads.size(), 32):
		pads[i].set_available(((mask >> i) & 1) == 1)
