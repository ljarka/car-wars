## Host-side per-car bookkeeping of a net match (split from `HostSession`, T-059): boost meters,
## `EXTERNAL_IMPULSE` flag ticks, replicated steer, lag-compensation history and the car part of the
## snapshot. Slots 0 / 1 are the players; co-op bots (slots 2+) come from `add` after `setup`.
## Public: `cars`, `add(car, meter)`, `clear()`, `size()`, `get_car(slot)`, `boost(slot)`,
## `step_boost(slot, delta)`, `flag_impulse(slot)`, `set_steer(slot, steer)`,
## `record(history, now_ms)`, `end_tick()`, `write_snapshot(state)`.
class_name HostCars
extends RefCounted

var cars: Array[ChassisPhysics] = []

var _boosts: Array[BoostMeter] = []
var _impulse_ticks: PackedInt32Array = PackedInt32Array()
var _steer: PackedInt32Array = PackedInt32Array()


func add(car: ChassisPhysics, meter: BoostMeter = null) -> void:
	var slot: int = cars.size()
	cars.append(car)
	_boosts.append(meter if meter != null else BoostMeter.new(Tuning.config))
	_impulse_ticks.append(0)
	_steer.append(0)
	if car == null:
		return
	car.control_mode = ChassisPhysics.ControlMode.AUTHORITATIVE
	car.ram_detected.connect(_on_ram.bind(slot))
	car.external_impulse_applied.connect(_on_impulse.bind(slot))


func clear() -> void:
	for slot: int in cars.size():
		if cars[slot] == null or not is_instance_valid(cars[slot]):
			continue
		cars[slot].ram_detected.disconnect(_on_ram.bind(slot))
		cars[slot].external_impulse_applied.disconnect(_on_impulse.bind(slot))
	cars.clear()
	_boosts.clear()
	_impulse_ticks.clear()
	_steer.clear()


func size() -> int:
	return cars.size()


func get_car(slot: int) -> ChassisPhysics:
	return cars[slot] if slot >= 0 and slot < cars.size() else null


func boost(slot: int) -> BoostMeter:
	return _boosts[slot]


func step_boost(slot: int, delta: float) -> void:
	if get_car(slot) == null:
		return
	_boosts[slot].tick(delta, cars[slot].drifting)
	cars[slot].boosting = _boosts[slot].is_active()


func flag_impulse(slot: int) -> void:
	_impulse_ticks[slot] = maxi(_impulse_ticks[slot], Tuning.get_int("net.impulse_flag_ticks"))


func set_steer(slot: int, steer: float) -> void:
	_steer[slot] = clampi(roundi(steer * 127.0), -127, 127)


func record(history: PositionHistory, now_ms: float) -> void:
	for i: int in cars.size():
		if cars[i] != null:
			history.record(i, cars[i].global_position, now_ms)


func end_tick() -> void:
	for i: int in _impulse_ticks.size():
		_impulse_ticks[i] = maxi(0, _impulse_ticks[i] - 1)


func write_snapshot(state: SnapshotState) -> void:
	for i: int in mini(state.cars.size(), cars.size()):
		var car: ChassisPhysics = cars[i]
		if car == null:
			continue
		var cs: CarState = car.capture_state()
		var sc: SnapshotState.Car = state.cars[i]
		sc.position = cs.position
		sc.rotation = cs.rotation
		sc.linear_velocity = cs.linear_velocity
		sc.angular_velocity = cs.angular_velocity
		sc.boost_meter = clampi(roundi(_boosts[i].value), 0, 100)
		sc.steer_visual = _steer[i]
		state.set_flag(i, SnapshotState.Flag.BOOSTING, car.boosting)
		state.set_flag(i, SnapshotState.Flag.DRIFTING, car.drifting)
		state.set_flag(i, SnapshotState.Flag.EXTERNAL_IMPULSE, _impulse_ticks[i] > 0)
		state.set_flag(i, SnapshotState.Flag.FROZEN, car.frozen_by_special)


func _on_impulse(_impulse: Vector3, slot: int) -> void:
	flag_impulse(slot)


func _on_ram(_other: ChassisPhysics, _closing: float, _dmg: float, slot: int) -> void:
	flag_impulse(slot)
