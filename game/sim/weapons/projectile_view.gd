## Visual projectile & tracer renderer for Host and Guest (ADR 0015, T-010/T-011).
## Host: mirrors `ProjectilePool.active_entries()`. Guest: snapshot reader on the interpolated
## playout state (same timeline as the delayed `projectile_exploded` blasts), spawning, moving,
## orienting (yaw/pitch) and freeing `Proj_<id>` nodes: mine disc, mortar shell, missile with a
## textured smoke trail, rocket. Also brief cosmetic hitscan (Auto-Cannon, Machine Gun) tracers on `weapon_fired`.
## Public: `setup(pool, authority)`, `teardown()`, `visual_node(proj_id) -> Node3D`, `visual_count()`,
## `tracer_count()`.
class_name ProjectileView
extends Node3D

const BULLET_SPEED_MPS: float = 120.0
const BULLET_LEN_M: float = 0.95
const MUZZLE_FLASH_S: float = 0.035
const SMOKE_TEX: String = "res://assets/generated/textures/smoke_flipbook.png"
const FIRE_TEX: String = "res://assets/generated/textures/fire_flipbook.png"
const TRAIL_TINT: Color = Color(0.85, 0.84, 0.8)
const TRAIL: Dictionary = {
	"direction": Vector3(0, 1, 0), "spread": 180.0, "initial_velocity_min": 0.2,
	"initial_velocity_max": 0.8, "gravity": Vector3(0, 0.6, 0), "scale_min": 0.5, "scale_max": 1.1,
	"angle_min": -180.0, "angle_max": 180.0, "anim_speed_min": 1.0, "anim_speed_max": 1.0,
	"ramp": [[0.0, Color(TRAIL_TINT, 0.0)], [0.1, Color(TRAIL_TINT, 0.8)],
		[1.0, Color(0.5, 0.48, 0.45, 0.0)]],
}

## Dropped Proximity Mine model (`tools/assets/weapons`, `landmine`); the pool keeps mines
## `MINE_REST_Y` above the ground (`ProximityMineWeapon`), the model's base sits on the ground.
const MINE_MODEL: String = "res://assets/generated/weapons/landmine.glb"
const MINE_REST_Y: float = 0.14

var _pool: ProjectilePool = null
var _mine_scene: PackedScene = null
var _nodes: Dictionary = {}  # proj_id: int -> Node3D
var _tracers: Array[Dictionary] = []
var _meshes: Dictionary = {}  # proj type -> Mesh
var _bullet_mesh: Mesh = null
var _muzzle_mesh: Mesh = null
var _trail_mat: ParticleProcessMaterial = null
var _trail_quad: QuadMesh = null
var _fire_quad: QuadMesh = null
var _active: bool = false
var _auth: Node = null
var _reader_cb: Callable = Callable()


func setup(pool: ProjectilePool = null, authority: Node = null) -> void:
	teardown()
	_auth = authority if authority != null else Authority
	_pool = pool
	if _meshes.is_empty():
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
	for n: Variant in _nodes.values():
		if is_instance_valid(n):
			(n as Node).queue_free()
	_nodes.clear()
	for t: Dictionary in _tracers:
		if is_instance_valid(t["node"]):
			(t["node"] as Node).queue_free()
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
			desired.append({"id": int(e["id"]), "type": int(e["type"]), "pos": e["position"],
				"yaw": float(e["yaw"]), "pitch": float(e["pitch"])})
		_sync_visuals(desired)
	var i: int = _tracers.size() - 1
	while i >= 0:
		var t: Dictionary = _tracers[i]
		t["left"] = float(t["left"]) - delta
		var n: Node3D = t["node"] as Node3D
		if float(t["left"]) <= 0.0 or not is_instance_valid(n):
			if is_instance_valid(n):
				n.queue_free()
			_tracers.remove_at(i)
		else:
			var vel: Vector3 = t["vel"] as Vector3
			if vel.length_squared() > 0.01:
				n.global_position += vel * delta
			else:
				var s: float = clampf(float(t["left"]) / MUZZLE_FLASH_S, 0.1, 1.0)
				n.scale = Vector3.ONE * s
		i -= 1


func _read_snapshot(playout: SnapshotState, _newest: SnapshotState) -> void:
	if not _active or playout == null or (_auth != null and _auth.is_authority):
		return
	var desired: Array[Dictionary] = []
	for p: SnapshotState.Projectile in playout.projectiles:
		desired.append({"id": p.id, "type": p.type, "pos": p.position, "yaw": p.yaw,
			"pitch": p.pitch})
	_sync_visuals(desired)


func _sync_visuals(desired: Array[Dictionary]) -> void:
	var keep: Dictionary = {}
	for item: Dictionary in desired:
		var pid: int = int(item["id"])
		keep[pid] = true
		var node: Node3D = _nodes.get(pid, null) as Node3D
		if node == null or not is_instance_valid(node):
			node = _make_node(pid, int(item["type"]))
			add_child(node)
			var trail: GPUParticles3D = node.get_node_or_null("Trail") as GPUParticles3D
			if trail != null:
				trail.process_material = _trail_mat  # set in-tree (4.6.3 particle-shader leak)
			var fire_t: GPUParticles3D = node.get_node_or_null("FireTrail") as GPUParticles3D
			if fire_t != null:
				fire_t.process_material = _trail_mat
			_nodes[pid] = node
		node.global_position = item["pos"] as Vector3
		if int(item["type"]) != WeaponRegistry.PROJ_MINE:
			node.global_rotation = Vector3(float(item["pitch"]), float(item["yaw"]), 0.0)
	for pid: Variant in _nodes.keys():
		if not keep.has(pid):
			if is_instance_valid(_nodes[pid]):
				(_nodes[pid] as Node).queue_free()
			_nodes.erase(pid)


## Live cosmetic hitscan tracers (tests / debug).
func tracer_count() -> int:
	return _tracers.size()


func _on_sim_event(kind: StringName, data: Dictionary) -> void:
	if not _active or kind != &"weapon_fired":
		return
	if not WeaponRegistry.is_hitscan(int(data.get("weapon_id", 0))):
		return
	var origin: Vector3 = data.get("origin", Vector3.ZERO) as Vector3
	var dir: Vector3 = (data.get("dir", Vector3.FORWARD) as Vector3).normalized()
	if dir.length_squared() < 0.01:
		return
	var target_pos: Vector3 = data.get("target_pos", origin + dir * 45.0) as Vector3
	var dist: float = clampf(origin.distance_to(target_pos), 1.5, 45.0)
	var up: Vector3 = Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
	var bullet := MeshInstance3D.new()
	bullet.mesh = _bullet_mesh
	bullet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bullet)
	bullet.global_position = origin + dir * (BULLET_LEN_M * 0.5)
	bullet.look_at(origin + dir * 10.0, up)
	_tracers.append({
		"node": bullet, "vel": dir * BULLET_SPEED_MPS,
		"left": maxf(0.05, dist / BULLET_SPEED_MPS),
	})
	var flash := MeshInstance3D.new()
	flash.mesh = _muzzle_mesh
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flash)
	flash.global_position = origin
	_tracers.append({"node": flash, "vel": Vector3.ZERO, "left": MUZZLE_FLASH_S})


func _make_node(pid: int, type: int) -> Node3D:
	var root := MeshInstance3D.new()
	root.name = "Proj_%d" % pid
	root.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if type == WeaponRegistry.PROJ_MINE:
		if _mine_scene != null:  # classic olive landmine with a red fuze dot, base on the ground
			var mine: Node3D = _mine_scene.instantiate() as Node3D
			mine.position = Vector3(0.0, -MINE_REST_Y, 0.0)
			root.add_child(mine)
		return root
	root.mesh = _meshes.get(type, _meshes[WeaponRegistry.PROJ_SHELL]) as Mesh
	if type == WeaponRegistry.PROJ_MISSILE or type == WeaponRegistry.PROJ_ROCKET or type == WeaponRegistry.PROJ_SHELL:
		var trail := GPUParticles3D.new()
		trail.name = "Trail"
		trail.amount = 28 if type == WeaponRegistry.PROJ_MISSILE else (24 if type == WeaponRegistry.PROJ_SHELL else 12)
		trail.lifetime = 0.85 if type == WeaponRegistry.PROJ_SHELL else (0.7 if type == WeaponRegistry.PROJ_MISSILE else 0.35)
		trail.local_coords = false
		trail.draw_pass_1 = _trail_quad
		trail.position = Vector3(0.0, 0.0, 0.45)
		root.add_child(trail)
	if type == WeaponRegistry.PROJ_SHELL:
		var fire := GPUParticles3D.new()
		fire.name = "FireTrail"
		fire.amount = 32
		fire.lifetime = 0.40
		fire.local_coords = false
		fire.draw_pass_1 = _fire_quad
		root.add_child(fire)
		var glow := OmniLight3D.new()
		glow.light_color = Color(1.0, 0.52, 0.12)
		glow.omni_range = 9.0
		glow.light_energy = 2.8
		root.add_child(glow)
	return root


func _build_shared_assets() -> void:
	_mine_scene = load(MINE_MODEL) as PackedScene
	_meshes[WeaponRegistry.PROJ_SHELL] = _mesh_sphere(0.34, Color(1.0, 0.92, 0.55), Color(1.0, 0.52, 0.08), 4.2, 14)
	_meshes[WeaponRegistry.PROJ_MISSILE] = _mesh_cyl(0.11, 0.11, 0.9, Color(0.9, 0.88, 0.82), 0.6, true)
	_meshes[WeaponRegistry.PROJ_ROCKET] = _mesh_cyl(0.06, 0.06, 0.5, Color(1.0, 0.4, 0.15), 1.2, true)
	_bullet_mesh = _mesh_cyl(0.025, 0.055, BULLET_LEN_M, Color(1.0, 0.9, 0.55), 3.2, true)
	_muzzle_mesh = _mesh_sphere(0.16, Color(1.0, 0.85, 0.45), Color(1.0, 0.65, 0.2), 4.0, 8)
	_trail_mat = ParticlePresets.build(TRAIL)
	var smoke := StandardMaterial3D.new()
	smoke.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke.vertex_color_use_as_albedo = true
	smoke.albedo_texture = load(SMOKE_TEX) as Texture2D
	smoke.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	smoke.particles_anim_h_frames = 4
	smoke.particles_anim_v_frames = 4
	smoke.particles_anim_loop = false
	_trail_quad = QuadMesh.new()
	_trail_quad.material = smoke
	_trail_quad.size = Vector2(0.7, 0.7)
	var fire_m := smoke.duplicate() as StandardMaterial3D
	fire_m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fire_m.albedo_texture = load(FIRE_TEX) as Texture2D
	_fire_quad = QuadMesh.new()
	_fire_quad.material = fire_m
	_fire_quad.size = Vector2(1.25, 1.25)


static func _mesh_sphere(radius: float, col: Color, emit: Color, glow: float, segs: int) -> Mesh:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = emit
	mat.emission_energy_multiplier = glow
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = segs
	s.rings = maxi(4, segs / 2)
	s.material = mat
	return s


## Emissive cylinder; `along_z` lays it on the flight axis (-Z forward).
static func _mesh_cyl(top: float, bottom: float, height: float, color: Color, glow: float,
		along_z: bool) -> Mesh:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = glow
	var cyl := CylinderMesh.new()
	cyl.top_radius = top
	cyl.bottom_radius = bottom
	cyl.height = height
	cyl.material = mat
	if not along_z:
		return cyl
	var arr: Array = cyl.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var rot: Basis = Basis(Vector3.RIGHT, -PI * 0.5)
	for i: int in verts.size():
		verts[i] = rot * verts[i]
		norms[i] = rot * norms[i]
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TANGENT] = null
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	out.surface_set_material(0, mat)
	return out
