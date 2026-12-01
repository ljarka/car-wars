## Visual projectile & tracer renderer for both Host and Guest (ADR 0015, T-010).
## On Host: mirrors `ProjectilePool.active_entries()`. On Guest: registers a snapshot reader and
## spawns/moves/frees visual `Mine_<id>` nodes from `SnapshotState.projectiles`. Also renders brief
## cosmetic Auto-Cannon tracer beams on `Authority.sim_event(&"weapon_fired")`.
## Public: `setup(pool)`, `teardown()`, `visual_node(proj_id) -> Node3D`, `visual_count() -> int`.
class_name ProjectileView
extends Node3D

const TRACER_LIFE_S: float = 0.065
const TRACER_LEN_M: float = 28.0

var _pool: ProjectilePool = null
var _nodes: Dictionary = {}  # proj_id: int -> Node3D
var _tracers: Array[Dictionary] = []
var _mine_mesh: CylinderMesh = null
var _tracer_mat: StandardMaterial3D = null
var _active: bool = false
var _auth: Node = null
var _reader_cb: Callable = Callable()


func _ready() -> void:
	_build_shared_assets()


func setup(pool: ProjectilePool = null, authority: Node = null) -> void:
	teardown()
	_auth = authority if authority != null else Authority
	_pool = pool
	if _mine_mesh == null:
		_build_shared_assets()
	_reader_cb = Callable(self, "_read_snapshot")
	_auth.register_snapshot_reader(_reader_cb)
	if not _auth.sim_event.is_connected(_on_sim_event):
		_auth.sim_event.connect(_on_sim_event)
	_active = true


func teardown() -> void:
	if not _active:
		return
	_active = false
	if _auth != null and is_instance_valid(_auth):
		if _reader_cb.is_valid():
			_auth.unregister_snapshot_reader(_reader_cb)
		if _auth.sim_event.is_connected(_on_sim_event):
			_auth.sim_event.disconnect(_on_sim_event)
	for id: Variant in _nodes:
		var n: Node3D = _nodes[id] as Node3D
		if n != null and is_instance_valid(n):
			n.queue_free()
	_nodes.clear()
	for t: Dictionary in _tracers:
		var tn: Node3D = t["node"] as Node3D
		if tn != null and is_instance_valid(tn):
			tn.queue_free()
	_tracers.clear()
	_pool = null
	_auth = null


func _exit_tree() -> void:
	teardown()


func visual_node(proj_id: int) -> Node3D:
	return _nodes.get(proj_id, null) as Node3D


func visual_count() -> int:
	return _nodes.size()


func _process(delta: float) -> void:
	if not _active:
		return
	if _auth != null and _auth.is_authority and _pool != null:
		var desired: Array[Dictionary] = []
		for e: Dictionary in _pool.active_entries():
			desired.append({"id": int(e["id"]), "type": int(e["type"]), "pos": e["position"] as Vector3})
		_sync_visuals(desired)
	var i: int = _tracers.size() - 1
	while i >= 0:
		_tracers[i]["left"] = float(_tracers[i]["left"]) - delta
		if float(_tracers[i]["left"]) <= 0.0:
			var tn: Node3D = _tracers[i]["node"] as Node3D
			if tn != null and is_instance_valid(tn):
				tn.queue_free()
			_tracers.remove_at(i)
		i -= 1


func _read_snapshot(_playout: SnapshotState, newest: SnapshotState) -> void:
	if not _active or newest == null or (_auth != null and _auth.is_authority):
		return
	var desired: Array[Dictionary] = []
	for p: SnapshotState.Projectile in newest.projectiles:
		desired.append({"id": p.id, "type": p.type, "pos": p.position})
	_sync_visuals(desired)


func _sync_visuals(desired: Array[Dictionary]) -> void:
	var keep: Dictionary = {}
	for item: Dictionary in desired:
		var pid: int = int(item["id"])
		keep[pid] = true
		var node: Node3D = _nodes.get(pid, null) as Node3D
		if node == null or not is_instance_valid(node):
			node = _make_mine_node(pid)
			add_child(node)
			_nodes[pid] = node
		node.global_position = item["pos"] as Vector3
	var stale: Array[int] = []
	for pid: Variant in _nodes:
		if not keep.has(pid):
			stale.append(int(pid))
	for pid: int in stale:
		var old: Node3D = _nodes[pid] as Node3D
		if old != null and is_instance_valid(old):
			old.queue_free()
		_nodes.erase(pid)


func _on_sim_event(kind: StringName, data: Dictionary) -> void:
	if not _active or kind != &"weapon_fired":
		return
	if int(data.get("weapon_id", 0)) != WeaponRegistry.AUTOCANNON:
		return
	var origin: Vector3 = data.get("origin", Vector3.ZERO) as Vector3
	var dir: Vector3 = (data.get("dir", Vector3.FORWARD) as Vector3).normalized()
	if dir.length_squared() < 0.01:
		return
	var beam := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.08, 0.08, TRACER_LEN_M)
	box.material = _tracer_mat
	beam.mesh = box
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)
	beam.global_position = origin + dir * (TRACER_LEN_M * 0.5)
	var up: Vector3 = Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
	beam.look_at(origin + dir * TRACER_LEN_M, up)
	_tracers.append({"node": beam, "left": TRACER_LIFE_S})


func _make_mine_node(pid: int) -> Node3D:
	var root := MeshInstance3D.new()
	root.name = "Mine_%d" % pid
	root.mesh = _mine_mesh
	root.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


func _build_shared_assets() -> void:
	var mine_mat := StandardMaterial3D.new()
	mine_mat.albedo_color = Color(0.95, 0.22, 0.08)
	mine_mat.emission_enabled = true
	mine_mat.emission = Color(1.0, 0.28, 0.06)
	mine_mat.emission_energy_multiplier = 2.4
	_mine_mesh = CylinderMesh.new()
	_mine_mesh.top_radius = 0.45
	_mine_mesh.bottom_radius = 0.55
	_mine_mesh.height = 0.24
	_mine_mesh.material = mine_mat
	_tracer_mat = StandardMaterial3D.new()
	_tracer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tracer_mat.albedo_color = Color(1.0, 0.85, 0.35)
	_tracer_mat.emission_enabled = true
	_tracer_mat.emission = Color(1.0, 0.78, 0.22)
	_tracer_mat.emission_energy_multiplier = 3.0
