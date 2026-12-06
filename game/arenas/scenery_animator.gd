## Local-only background animations for arena scenery (zero network cost): spins windmill rotors,
## rotates rooftop radar dishes, and pulses helipad corner beacons.
## Public: `rotors`, `radars`, `beacons`, `register_scenery(node, path)`, `add_beacon_mat(mat)`.
class_name SceneryAnimator
extends Node

var rotors: Array[Node3D] = []
var radars: Array[Node3D] = []
var beacons: Array[StandardMaterial3D] = []
var _time_s: float = 0.0


func register_scenery(node: Node3D, path: String) -> void:
	if node == null:
		return
	var rotor: Node3D = node.find_child("rotor", true, false) as Node3D
	if rotor != null:
		rotors.append(rotor)
	if path.ends_with("radarEquipment.glb"):
		radars.append(node)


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
	if not beacons.is_empty():
		var pulse: float = 1.0 + 1.4 * (0.5 + 0.5 * sin(_time_s * 4.2))
		for m: StandardMaterial3D in beacons:
			m.emission_energy_multiplier = pulse
