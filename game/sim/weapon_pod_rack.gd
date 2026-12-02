## Mounts and syncs visible weapon pods on a car chassis: permanent built-in MG (`builtin_mg` in
## the `.glb` or fallback `RightMount` pod) plus every secondary weapon currently in `inventory`.
class_name WeaponPodRack
extends RefCounted

var _mg_node: Node3D = null
var _mg_is_builtin: bool = false
var _pods: Dictionary = {}


func mg_node() -> Node3D:
	return _mg_node


func pod_for(weapon_id: int) -> Node3D:
	if WeaponRegistry.is_infinite(weapon_id):
		return _mg_node
	return _pods.get(weapon_id, null) as Node3D


func all_nodes() -> Array[Node3D]:
	var out: Array[Node3D] = []
	if _mg_node != null and is_instance_valid(_mg_node):
		out.append(_mg_node)
	for node: Variant in _pods.values():
		if node is Node3D and is_instance_valid(node):
			out.append(node as Node3D)
	return out


func sync(car: ChassisPhysics, inventory: Array[Dictionary], auth: Node, slot: int) -> void:
	if (_mg_node == null or not is_instance_valid(_mg_node)) and car != null and is_instance_valid(car):
		_mg_node = car.find_child("builtin_mg", true, false) as Node3D
		_mg_is_builtin = _mg_node != null
		if not _mg_is_builtin:
			var mg_m: Node3D = car.get_node_or_null(WeaponRegistry.mount_name(WeaponRegistry.DEFAULT_WEAPON)) as Node3D
			var mg_w: WeaponBase = WeaponRegistry.create(WeaponRegistry.DEFAULT_WEAPON) if mg_m != null else null
			if mg_w != null:
				_mg_node = mg_w.build_pod_mesh()
				mg_m.add_child(_mg_node)
	var wanted: Dictionary = {}
	for entry: Dictionary in inventory:
		var wid: int = int(entry.get("id", WeaponRegistry.NONE))
		if wid != WeaponRegistry.NONE and not WeaponRegistry.is_infinite(wid):
			wanted[wid] = int(entry.get("ammo", 0))
	for wid: int in _pods.keys():
		if not wanted.has(wid):
			var old: Node3D = _pods[wid] as Node3D
			if old != null and is_instance_valid(old):
				old.queue_free()
			_pods.erase(wid)
	if car == null or not is_instance_valid(car):
		return
	for wid: int in wanted.keys():
		var ammo: int = int(wanted[wid])
		if _pods.has(wid) and is_instance_valid(_pods[wid]):
			var cur: Node3D = _pods[wid] as Node3D
			if wid == WeaponRegistry.MINE:
				cur.position = Vector3(0.0, -0.10, 0.22) if wanted.has(WeaponRegistry.SKY_MORTAR) else Vector3.ZERO
			_sync_ammo_nodes(cur, ammo)
			continue
		var mount: Node3D = car.get_node_or_null(WeaponRegistry.mount_name(wid)) as Node3D
		var wpn: WeaponBase = WeaponRegistry.create(wid) if mount != null else null
		if wpn == null:
			continue
		var pod: Node3D = wpn.build_pod_mesh()
		if wid == WeaponRegistry.MINE and wanted.has(WeaponRegistry.SKY_MORTAR):
			pod.position = Vector3(0.0, -0.10, 0.22)
		mount.add_child(pod)
		var spinner: PodSpinner = pod.get_node_or_null("Spinner") as PodSpinner
		if spinner != null:
			spinner.setup(auth, slot, wid)
		_sync_ammo_nodes(pod, ammo)
		_pods[wid] = pod


static func _sync_ammo_nodes(pod: Node3D, ammo: int) -> void:
	for i: int in range(1, 4):
		var m: Node3D = pod.find_child("ammo_%d" % i, true, false) as Node3D
		if m != null:
			m.visible = ammo >= i


func clear() -> void:
	for node: Variant in _pods.values():
		if node is Node3D and is_instance_valid(node):
			(node as Node3D).queue_free()
	_pods.clear()
	if not _mg_is_builtin and _mg_node != null and is_instance_valid(_mg_node):
		_mg_node.queue_free()
	_mg_node = null
	_mg_is_builtin = false
