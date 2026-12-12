## Drone Crate rules (T-053): a `PickupManager` pad of kind `"drone"` (`drone_crate.glb`) turns the
## car into a hover drone (`ChassisPhysics.hovering`, `HoverModel`) for `match.drone_duration_s`;
## picking another one while flying restarts the time. When the time is up the car switches back
## only once there is ground in hover reach (`ChassisPhysics.hover_has_ground()`), so a drone that
## runs out over a roof edge keeps sinking slowly instead of dropping. Pad respawn
## `match.drone_respawn_s`. Authority only; the Guest sees `SnapshotState.Flag.DRONE`.
## Public: `KIND`, `setup(slot_count)`, `apply(car, slot) -> bool`, `tick(cars, delta)`,
## `time_left_s(slot)`, `reset_round(cars)`, `write_snapshot(state, cars)`, `read_snapshot(newest, cars)`,
## static `respawn_s()`.
class_name DroneCrate
extends RefCounted

const KIND: String = "drone"

var _left_s: PackedFloat32Array = PackedFloat32Array()


func setup(slot_count: int) -> void:
	_left_s.resize(slot_count)
	_left_s.fill(0.0)


func apply(car: ChassisPhysics, slot: int) -> bool:
	if car == null or not is_instance_valid(car) or slot < 0 or slot >= _left_s.size():
		return false
	car.hovering = true
	_left_s[slot] = Tuning.get_float("match.drone_duration_s")
	return true


## Authority, every physics tick (sim time).
func tick(cars: Array[ChassisPhysics], delta: float) -> void:
	for i: int in mini(cars.size(), _left_s.size()):
		var car: ChassisPhysics = cars[i]
		if car == null or not is_instance_valid(car) or not car.hovering:
			continue
		_left_s[i] = maxf(0.0, _left_s[i] - delta)
		if _left_s[i] <= 0.0 and car.hover_has_ground():
			car.hovering = false


func time_left_s(slot: int) -> float:
	return _left_s[slot] if slot >= 0 and slot < _left_s.size() else 0.0


func reset_round(cars: Array[ChassisPhysics]) -> void:
	_left_s.fill(0.0)
	for car: ChassisPhysics in cars:
		if car != null and is_instance_valid(car):
			car.hovering = false


func write_snapshot(state: SnapshotState, cars: Array[ChassisPhysics]) -> void:
	for i: int in mini(cars.size(), SnapshotState.CAR_COUNT):
		if cars[i] != null and is_instance_valid(cars[i]):
			state.set_flag(i, SnapshotState.Flag.DRONE, cars[i].hovering)


## Guest: both cars (own predicted, remote puppet) follow the Host's flag.
func read_snapshot(newest: SnapshotState, cars: Array[ChassisPhysics]) -> void:
	for i: int in mini(cars.size(), newest.cars.size()):
		if cars[i] != null and is_instance_valid(cars[i]):
			cars[i].hovering = newest.has_flag(i, SnapshotState.Flag.DRONE)


static func respawn_s() -> float:
	return Tuning.get_float("match.drone_respawn_s")
