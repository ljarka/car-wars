## Local-only background animations for arena scenery (zero network cost): spins windmill rotors,
## rotates rooftop radar dishes, pulses helipad corner beacons, and lifts roll-up garage doors
## (`shutter` node of `garage_door.glb`, T-033) while any car is within `DOOR_RANGE_M` — visual
## only (no collision), so Host and Guest never disagree about the car park.
## Public: `rotors`, `radars`, `beacons`, `doors`, `register_scenery(node, path)`,
## `add_beacon_mat(mat)`, `door_open(i) -> float` (0 closed .. 1 open).
class_name SceneryAnimator
extends Node

var rotors: Array[Node3D] = []
var radars: Array[Node3D] = []
var beacons: Array[StandardMaterial3D] = []
## Roll-up door shutters and their closed (rest) positions / openness.
var doors: Array[Node3D] = []
const DOOR_RANGE_M: float = 22.0
## Shutter height; opening rolls it up into the housing (it shrinks from the bottom).
const DOOR_SHUTTER_M: float = 3.3
const DOOR_ROLLED: float = 0.04
const DOOR_SPEED: float = 1.6
const CAR_SCAN_S: float = 0.25
var _door_rest: Array[Vector3] = []
var _door_open: PackedFloat32Array = PackedFloat32Array()
var _cars: Array[Node3D] = []
var _scan_left: float = 0.0
var _time_s: float = 0.0


func register_scenery(node: Node3D, path: String) -> void:
	if node == null:
		return
	var rotor: Node3D = node.find_child("rotor", true, false) as Node3D
	if rotor != null:
		rotors.append(rotor)
	if path.ends_with("radarEquipment.glb"):
		radars.append(node)
	if path.ends_with("garage_door.glb"):
		var shutter: Node3D = node.find_child("shutter", true, false) as Node3D
		if shutter != null:
			doors.append(shutter)
			_door_rest.append(shutter.position)
			_door_open.append(0.0)


func door_open(i: int) -> float:
	return _door_open[i] if i >= 0 and i < _door_open.size() else 0.0


func add_beacon_mat(mat: StandardMaterial3D) -> void:
	if mat != null:
		beacons.append(mat)


func _process(delta: float) -> void:
	_time_s += delta
	for r: Node3D in rotors:
		if is_instance_valid(r):
			r.rotate_z(delta * 1.1)
	for rad: Node3D in radars:
		if is_instance_valid(rad):
			rad.rotate_y(delta * 1.4)
	if not doors.is_empty():
		_update_doors(delta)
	if not beacons.is_empty():
		var pulse: float = 1.0 + 1.4 * (0.5 + 0.5 * sin(_time_s * 4.2))
		for m: StandardMaterial3D in beacons:
			m.emission_energy_multiplier = pulse


func _update_doors(delta: float) -> void:
	_scan_left -= delta
	if _scan_left <= 0.0:
		_scan_left = CAR_SCAN_S
		_cars.clear()
		for n: Node in get_tree().root.find_children("*", "RigidBody3D", true, false):
			if n is ChassisPhysics:
				_cars.append(n as Node3D)
	for i: int in doors.size():
		var door: Node3D = doors[i]
		if not is_instance_valid(door):
			continue
		var near: bool = false
		for car: Node3D in _cars:
			if is_instance_valid(car) and car.global_position.distance_to(door.global_position) < DOOR_RANGE_M:
				near = true
				break
		_door_open[i] = move_toward(_door_open[i], 1.0 if near else 0.0, delta * DOOR_SPEED)
		var s: float = 1.0 - (1.0 - DOOR_ROLLED) * _door_open[i]
		door.scale = Vector3(1.0, s, 1.0)
		door.position = _door_rest[i] + Vector3.UP * DOOR_SHUTTER_M * (1.0 - s)
