## Vehicle HP core (ADR 0015, T-010): tracks `hp` / `max_hp` from `vehicles.<id>.max_hp`,
## invulnerability on `SimClock`, consumes chassis `ram_detected`, aggregates rapid Auto-Cannon
## `hit_confirmed` events per `weapons.autocannon_agg_ms`, and registers snapshot writer/reader.
## Public: `slot`, `hp`, `max_hp`, `invulnerable`, `setup(car, slot)`, `teardown()`,
## `apply_damage(amount, source, hit_pos)`, `queue_aggregated_damage(amount, source, hit_pos)`,
## `heal(amount)`, `set_hp(value)`, `set_invulnerable(duration_s)`, `is_alive()`, `reset_round()`,
## `allies` (T-059: rams by these cars do no damage), `hp_scale`, signal `hp_changed(slot, hp, max_hp)`. `exclusive_source` (T-013): when set, only damage with that
## `source` lands (a car held in the Compactor is immune to everything else).
class_name DamageHull
extends Node

signal hp_changed(slot: int, hp: int, max_hp: int)

var slot: int = 0
var hp: int = 100
var max_hp: int = 100
var invulnerable: bool = false
var exclusive_source: String = ""
var allies: Array[ChassisPhysics] = []
## T-063: multiplies the car's max HP (tournament boss); applied from the next `reset_round()`.
var hp_scale: float = 1.0

var _car: ChassisPhysics = null
var _invuln_left_s: float = 0.0
var _agg_dmg: int = 0
var _agg_source: String = ""
var _agg_pos: Vector3 = Vector3.ZERO
var _agg_timer_s: float = 0.0
var _active: bool = false
var _auth: Node = null
var _writer_cb: Callable = Callable()
var _reader_cb: Callable = Callable()


func setup(car: ChassisPhysics, p_slot: int, authority: Node = null) -> void:
	teardown()
	_auth = authority if authority != null else Authority
	_car = car
	slot = p_slot
	var vid: String = _car.vehicle_id if _car != null else "prototype"
	max_hp = Tuning.get_int("vehicles.%s.max_hp" % vid)
	hp = max_hp
	invulnerable = false
	_invuln_left_s = 0.0
	_agg_dmg = 0
	_agg_timer_s = 0.0
	if _car != null and not _car.ram_detected.is_connected(_on_ram_detected):
		_car.ram_detected.connect(_on_ram_detected)
	_writer_cb = Callable(self, "_write_snapshot")
	_reader_cb = Callable(self, "_read_snapshot")
	_auth.register_snapshot_writer(_writer_cb)
	_auth.register_snapshot_reader(_reader_cb)
	_active = true
	hp_changed.emit(slot, hp, max_hp)


func teardown() -> void:
	if not _active:
		return
	_active = false
	if _car != null and is_instance_valid(_car) and _car.ram_detected.is_connected(_on_ram_detected):
		_car.ram_detected.disconnect(_on_ram_detected)
	if _auth != null and is_instance_valid(_auth):
		if _writer_cb.is_valid():
			_auth.unregister_snapshot_writer(_writer_cb)
		if _reader_cb.is_valid():
			_auth.unregister_snapshot_reader(_reader_cb)
	_car = null
	_auth = null


func _exit_tree() -> void:
	teardown()


func is_alive() -> bool:
	return hp > 0


func reset_round() -> void:
	if _auth == null or not _auth.require(&"set_hp"):
		return
	var vid: String = _car.vehicle_id if _car != null else "prototype"
	max_hp = roundi(Tuning.get_int("vehicles.%s.max_hp" % vid) * hp_scale)
	hp = max_hp
	invulnerable = false
	exclusive_source = ""
	_invuln_left_s = 0.0
	_agg_dmg = 0
	_agg_timer_s = 0.0
	hp_changed.emit(slot, hp, max_hp)


func set_hp(value: int) -> void:
	if _auth == null or not _auth.require(&"set_hp"):
		return
	var clamped: int = clampi(value, 0, max_hp)
	if clamped != hp:
		hp = clamped
		hp_changed.emit(slot, hp, max_hp)


func set_invulnerable(duration_s: float) -> void:
	if _auth == null or not _auth.require(&"apply_damage"):
		return
	_invuln_left_s = maxf(_invuln_left_s, duration_s)
	invulnerable = _invuln_left_s > 0.0


## Authority-guarded damage. Emits `hit_confirmed` and returns actual HP lost.
func apply_damage(amount: int, source: String, hit_pos: Vector3 = Vector3.ZERO) -> int:
	if _auth == null or not _auth.require(&"apply_damage"):
		return 0
	if amount <= 0 or invulnerable or hp <= 0 or _excluded(source):
		return 0
	var lost: int = mini(hp, amount)
	hp -= lost
	hp_changed.emit(slot, hp, max_hp)
	var pos: Vector3 = hit_pos if hit_pos != Vector3.ZERO else (_car.global_position if _car != null else Vector3.ZERO)
	_auth.emit(&"hit_confirmed", {
		"target": slot, "dmg": lost, "hp_after": hp, "pos": pos, "source": source,
	})
	return lost


## Authority-guarded damage for rapid-fire weapons (e.g. Auto-Cannon): updates HP immediately but
## aggregates `hit_confirmed` events over `weapons.autocannon_agg_ms` to keep reliable JSON lean.
func queue_aggregated_damage(amount: int, source: String, hit_pos: Vector3) -> int:
	if _auth == null or not _auth.require(&"apply_damage"):
		return 0
	if amount <= 0 or invulnerable or hp <= 0 or _excluded(source):
		return 0
	var lost: int = mini(hp, amount)
	hp -= lost
	hp_changed.emit(slot, hp, max_hp)
	_agg_dmg += lost
	_agg_source = source
	_agg_pos = hit_pos
	if hp <= 0:
		_flush_aggregated()
	return lost


func _excluded(source: String) -> bool:
	return exclusive_source != "" and source != exclusive_source


func heal(amount: int) -> int:
	if _auth == null or not _auth.require(&"set_hp"):
		return 0
	if amount <= 0 or hp <= 0 or hp >= max_hp:
		return 0  # a wreck stays a wreck until the next round
	var gained: int = mini(max_hp - hp, amount)
	hp += gained
	hp_changed.emit(slot, hp, max_hp)
	return gained


func _physics_process(delta: float) -> void:
	if not _active or _auth == null or not _auth.is_authority:
		return
	if _invuln_left_s > 0.0:
		_invuln_left_s = maxf(0.0, _invuln_left_s - delta)
		invulnerable = _invuln_left_s > 0.0
	if _agg_dmg > 0:
		_agg_timer_s += delta
		var window_s: float = float(Tuning.get_int("weapons.autocannon_agg_ms")) / 1000.0
		if _agg_timer_s >= window_s:
			_flush_aggregated()


func _flush_aggregated() -> void:
	if _agg_dmg <= 0 or _auth == null:
		return
	var dmg: int = _agg_dmg
	_agg_dmg = 0
	_agg_timer_s = 0.0
	_auth.emit(&"hit_confirmed", {
		"target": slot, "dmg": dmg, "hp_after": hp, "pos": _agg_pos, "source": _agg_source,
	})


func _on_ram_detected(other: ChassisPhysics, _closing_speed: float, dmg: float) -> void:
	if _auth == null or not _auth.is_authority or allies.has(other):
		return
	var pos: Vector3 = _car.global_position if _car != null else Vector3.ZERO
	apply_damage(maxi(1, roundi(dmg)), "ram", pos)


func _write_snapshot(state: SnapshotState) -> void:
	if slot < 0 or slot >= state.cars.size():
		return
	state.cars[slot].hp = clampi(hp, 0, 255)
	state.set_flag(slot, SnapshotState.Flag.INVULNERABLE, invulnerable)


func _read_snapshot(_playout: SnapshotState, newest: SnapshotState) -> void:
	if newest == null or slot < 0 or slot >= newest.cars.size():
		return
	var new_hp: int = newest.cars[slot].hp
	invulnerable = newest.has_flag(slot, SnapshotState.Flag.INVULNERABLE)
	if new_hp != hp:
		hp = new_hp
		hp_changed.emit(slot, hp, max_hp)
