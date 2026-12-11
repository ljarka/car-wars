## Local-only background animations for arena scenery (zero network cost): spins windmill rotors,
## slowly sweeps rooftop radar dishes about their own centre (a tracking dish: +-RADAR_SWEEP_RAD,
## eased, with a pause at each end; it used to spin about the model origin ~2.5 m off the dish,
## orbiting the roof), and pulses helipad corner beacons.
## Public: `rotors`, `radars`, `beacons`, `register_scenery(node, path)`, `add_beacon_mat(mat)`.
class_name SceneryAnimator
extends Node

var rotors: Array[Node3D] = []
var radars: Array[Node3D] = []
var beacons: Array[StandardMaterial3D] = []
const RADAR_SWEEP_RAD: float = 0.75
const RADAR_PERIOD_S: float = 16.0
var _time_s: float = 0.0
var _radar_base: Array[Transform3D] = []
var _radar_pivot: Array[Vector3] = []   # dish centre in the node's local space
var _radar_phase: Array[float] = []


func register_scenery(node: Node3D, path: String) -> void:
	if node == null:
		return
	var rotor: Node3D = node.find_child("rotor", true, false) as Node3D
	if rotor != null:
		rotors.append(rotor)
	if path.ends_with("radarEquipment.glb"):
		radars.append(node)
		_radar_base.append(node.transform)
		_radar_pivot.append(_local_centre(node))
		_radar_phase.append(float(radars.size()) * 0.37)


func add_beacon_mat(mat: StandardMaterial3D) -> void:
	if mat != null:
		beacons.append(mat)


func _process(delta: float) -> void:
	_time_s += delta
	for r: Node3D in rotors:
		if is_instance_valid(r):
			r.rotate_z(delta * 1.1)
	for i: int in radars.size():
		var rad: Node3D = radars[i]
		if is_instance_valid(rad):
			rad.transform = _radar_base[i] * radar_sweep(_radar_pivot[i], _time_s / RADAR_PERIOD_S + _radar_phase[i])
	if not beacons.is_empty():
		var pulse: float = 1.0 + 1.4 * (0.5 + 0.5 * sin(_time_s * 4.2))
		for m: StandardMaterial3D in beacons:
			m.emission_energy_multiplier = pulse


## Local sweep transform about `pivot` at cycle position `t` (cycles): eased swing with a dwell at
## both ends (smoothstep of a triangle wave), so it reads as a motor-driven tracking dish.
static func radar_sweep(pivot: Vector3, t: float) -> Transform3D:
	var tri: float = 1.0 - absf(fposmod(t, 1.0) * 2.0 - 1.0)       # 0..1..0
	var e: float = smoothstep(0.15, 0.85, tri) * 2.0 - 1.0           # -1..1, dwells at the ends
	var rot := Transform3D(Basis(Vector3.UP, e * RADAR_SWEEP_RAD), Vector3.ZERO)
	return Transform3D(Basis(), pivot) * rot * Transform3D(Basis(), -pivot)


func _local_centre(node: Node3D) -> Vector3:
	var box := AABB()
	var first: bool = true
	for mi: Node in node.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi as MeshInstance3D
		var b: AABB = _relative(node, m) * m.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return Vector3(box.get_center().x, 0.0, box.get_center().z)


func _relative(root: Node3D, n: Node3D) -> Transform3D:
	var xf: Transform3D = Transform3D()
	var cur: Node = n
	while cur != null and cur != root:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf
