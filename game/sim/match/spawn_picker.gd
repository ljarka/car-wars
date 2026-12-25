## Picks where a car comes back in the middle of a round (fall-off, Compactor release): the nearest
## arena spawn no other car stands on, so two cars are never put inside each other.
## Public (static): `CLEAR_M`, `pick(spawns, near, slot, cars, taken, fallback) -> Transform3D`.
class_name SpawnPicker
extends RefCounted

## A spawn closer than this (horizontally) to another car is occupied: one car length.
const CLEAR_M: float = 4.5


## `taken`: spots handed out this very tick, before the cars got there. With every spawn occupied
## the one with the most room wins; without spawns `fallback` is returned.
static func pick(spawns: Array[Transform3D], near: Vector3, slot: int, cars: Array[ChassisPhysics],
		taken: Array[Vector3] = [], fallback: Transform3D = Transform3D.IDENTITY) -> Transform3D:
	var best: Transform3D = fallback
	var best_d: float = INF
	var roomiest: Transform3D = fallback
	var most_room: float = -1.0
	for xf: Transform3D in spawns:
		var room: float = _room(xf.origin, slot, cars, taken)
		if room > most_room:
			most_room = room
			roomiest = xf
		var d: float = _flat_distance(xf.origin, near)
		if room >= CLEAR_M and d < best_d:
			best_d = d
			best = xf
	return best if best_d < INF else roomiest


static func _room(at: Vector3, slot: int, cars: Array[ChassisPhysics], taken: Array[Vector3]) -> float:
	var room: float = INF
	for i: int in cars.size():
		if i != slot and is_instance_valid(cars[i]):
			room = minf(room, _flat_distance(at, cars[i].global_position))
	for p: Vector3 in taken:
		room = minf(room, _flat_distance(at, p))
	return room


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
