## Prototype's Special (`spc:star_cannon`): a heavy forward-aiming cannon mounted on the car that
## fires a single high-powered spinning 3D glowing 5-point star projectile straight ahead.
class_name StarCannonSpecial
extends Node3D

const REF_ID: String = "spc:star_cannon"
const SPEED_MPS: float = 48.0
const MAX_LIFE_S: float = 1.8
const DAMAGE: int = 52
const KNOCKBACK_MPS: float = 10.0
const HIT_MASK: int = 3  # world (1) + vehicles (2)
const FIRE_TEX: String = "res://assets/generated/textures/fire_flipbook.png"

var _car: ChassisPhysics = null
var _slot: int = 0
var _cars: Array[ChassisPhysics] = []
var _hulls: Array[DamageHull] = []
var _explosions: ExplosionPool = null
var _loadout: WeaponLoadout = null
var _auth: Node = null
var _cannon: Node3D = null
var _barrel: Node3D = null
var _recoil: float = 0.0
var _hide_after_s: float = -1.0
var _shots: Array[Dictionary] = []
var _star_mesh: Mesh = null


func setup(car: ChassisPhysics, slot: int, cars: Array[ChassisPhysics], hulls: Array[DamageHull],
		explosions: ExplosionPool, loadout: WeaponLoadout = null, authority: Node = null) -> void:
	_car = car
	_slot = slot
	_cars = cars
	_hulls = hulls
	_explosions = explosions
	_loadout = loadout
	_auth = authority if authority != null else Authority
	_star_mesh = _build_star_mesh()
	_mount_cannon()
	if _loadout != null:
		_loadout.loadout_changed.connect(_on_loadout_changed)
		_cannon.visible = _loadout.special_charges > 0 if _cannon != null else false
	elif _cannon != null:
		_cannon.visible = false


func teardown() -> void:
	cancel("teardown")
	if _loadout != null and is_instance_valid(_loadout) and _loadout.loadout_changed.is_connected(_on_loadout_changed):
		_loadout.loadout_changed.disconnect(_on_loadout_changed)
	_loadout = null
	if _cannon != null and is_instance_valid(_cannon):
		_cannon.queue_free()
	_cannon = null
	_barrel = null
	_car = null
	_cars.clear()
	_hulls.clear()
	_auth = null


func _on_loadout_changed(p_slot: int, _wid: int, _ammo: int, charges: int) -> void:
	if p_slot != _slot or _cannon == null or not is_instance_valid(_cannon):
		return
	if charges > 0:
		_hide_after_s = -1.0
		_cannon.visible = true
	elif _recoil > 0.0:
		_hide_after_s = 0.45
	else:
		_hide_after_s = -1.0
		_cannon.visible = false


func cancel(_why: String) -> void:
	_hide_after_s = -1.0
	if _cannon != null and is_instance_valid(_cannon):
		_cannon.visible = _loadout != null and _loadout.special_charges > 0
	for s: Dictionary in _shots:
		var node: Node3D = s.get("node") as Node3D
		if node != null and is_instance_valid(node):
			node.queue_free()
	_shots.clear()


func try_activate() -> bool:
	if _car == null or not is_instance_valid(_car) or _auth == null or not _auth.is_authority:
		return false
	var fwd: Vector3 = (-_car.global_basis.z).normalized()
	var other_slot: int = 1 - _slot if _cars.size() >= 2 else -1
	var foe: ChassisPhysics = _cars[other_slot] if other_slot >= 0 else null
	var dir: Vector3 = fwd
	if foe != null and is_instance_valid(foe):
		var to_foe: Vector3 = (foe.global_position + Vector3.UP * 0.45) - (_car.global_position + Vector3.UP * 0.75)
		if to_foe.length() <= 65.0 and fwd.angle_to(to_foe.normalized()) <= deg_to_rad(10.0):
			dir = to_foe.normalized()
	var origin: Vector3 = _barrel.global_position - _barrel.global_basis.z * 0.75 \
		if _barrel != null and is_instance_valid(_barrel) \
		else _car.global_position + fwd * 1.6 + Vector3.UP * 0.85
	_recoil = 0.28
	var node: Node3D = _spawn_star_node(origin, dir)
	_shots.append({"node": node, "pos": origin, "vel": dir * SPEED_MPS, "age": 0.0, "foe": other_slot})
	HapticsDirector.play(&"weapon_recoil")
	return true


func _physics_process(delta: float) -> void:
	if _hide_after_s > 0.0:
		_hide_after_s -= delta
		if _hide_after_s <= 0.0:
			_hide_after_s = -1.0
			if _cannon != null and is_instance_valid(_cannon):
				_cannon.visible = _loadout != null and _loadout.special_charges > 0
	if _barrel != null and is_instance_valid(_barrel):
		_recoil = maxf(0.0, _recoil - delta * 1.4)
		_barrel.position.z = _recoil
	if _shots.is_empty() or _car == null or not is_instance_valid(_car):
		return
	var space: PhysicsDirectSpaceState3D = _car.get_world_3d().direct_space_state
	var i: int = _shots.size() - 1
	while i >= 0:
		var s: Dictionary = _shots[i]
		var age: float = float(s["age"]) + delta
		s["age"] = age
		var pos: Vector3 = s["pos"] as Vector3
		var vel: Vector3 = s["vel"] as Vector3
		var next_pos: Vector3 = pos + vel * delta
		var q := PhysicsRayQueryParameters3D.create(pos, next_pos, HIT_MASK, [_car.get_rid()])
		q.hit_from_inside = true
		var hit: Dictionary = space.intersect_ray(q)
		var node: Node3D = s["node"] as Node3D
		if not hit.is_empty() or age >= MAX_LIFE_S:
			var impact: Vector3 = (hit["position"] as Vector3) if not hit.is_empty() else next_pos
			if not hit.is_empty():
				var col: Object = hit.get("collider")
				var foe_slot: int = int(s["foe"])
				if foe_slot >= 0 and foe_slot < _cars.size() and col == _cars[foe_slot]:
					if foe_slot < _hulls.size() and _hulls[foe_slot] != null and _hulls[foe_slot].is_alive():
						_hulls[foe_slot].apply_damage(DAMAGE, REF_ID, impact)
					var push: Vector3 = vel.normalized() * KNOCKBACK_MPS + Vector3.UP * 1.6
					_cars[foe_slot].apply_external_impulse(push * _cars[foe_slot].mass)
				elif col != null and col.has_method(&"apply_prop_damage"):
					col.call(&"apply_prop_damage", DAMAGE, REF_ID)
			if _explosions != null and is_instance_valid(_explosions):
				_explosions.spawn(impact, 1.45)
			if node != null and is_instance_valid(node):
				node.queue_free()
			_shots.remove_at(i)
		else:
			s["pos"] = next_pos
			if node != null and is_instance_valid(node):
				node.global_position = next_pos
				node.rotate_object_local(Vector3.FORWARD, delta * 14.0)
		i -= 1


func _mount_cannon() -> void:
	if _car == null:
		return
	var mount: Node3D = _car.get_node_or_null("HoodMount") as Node3D
	if mount == null:
		return
	_cannon = Node3D.new()
	_cannon.name = "StarCannonPod"
	_cannon.position = Vector3(0.0, 0.0, 0.06)
	mount.add_child(_cannon)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.18, 0.19, 0.21)
	steel.metallic = 0.85
	steel.roughness = 0.35
	var chrome := StandardMaterial3D.new()
	chrome.albedo_color = Color(0.92, 0.86, 0.62)
	chrome.metallic = 0.92
	chrome.roughness = 0.22
	var base := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(0.36, 0.24, 0.56)
	bmesh.material = steel
	base.mesh = bmesh
	base.position = Vector3(0.0, 0.04, 0.05)
	_cannon.add_child(base)
	_barrel = Node3D.new()
	_barrel.position = Vector3(0.0, 0.12, 0.0)
	_cannon.add_child(_barrel)
	var tube := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.11
	cyl.bottom_radius = 0.13
	cyl.height = 1.05
	cyl.material = steel
	tube.mesh = cyl
	tube.rotation_degrees.x = 90.0
	tube.position = Vector3(0.0, 0.0, -0.45)
	_barrel.add_child(tube)
	var muzzle := MeshInstance3D.new()
	var mmesh := CylinderMesh.new()
	mmesh.top_radius = 0.15
	mmesh.bottom_radius = 0.12
	mmesh.height = 0.18
	mmesh.material = chrome
	muzzle.mesh = mmesh
	muzzle.rotation_degrees.x = 90.0
	muzzle.position = Vector3(0.0, 0.0, -0.96)
	_barrel.add_child(muzzle)


func _spawn_star_node(pos: Vector3, dir: Vector3) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	root.global_position = pos
	if dir.length_squared() > 0.001 and absf(dir.normalized().dot(Vector3.UP)) < 0.99:
		root.look_at(pos + dir, Vector3.UP)
	var mi := MeshInstance3D.new()
	mi.mesh = _star_mesh
	root.add_child(mi)
	var halo := MeshInstance3D.new()
	var hmesh := SphereMesh.new()
	hmesh.radius = 0.92; hmesh.height = 1.84
	hmesh.material = _add_mat(Color(1.0, 0.92, 0.45, 0.42))
	halo.mesh = hmesh
	root.add_child(halo)
	var glint_mat: StandardMaterial3D = _add_mat(Color(1.0, 0.99, 0.85, 0.9))
	glint_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for ang: float in [0.0, 45.0, 90.0, 135.0]:
		var ray := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(2.4, 0.13); qm.material = glint_mat
		ray.mesh = qm; ray.rotation_degrees.z = ang
		root.add_child(ray)
	root.add_child(_build_sparkle_trail())
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.92, 0.48)
	light.omni_range = 14.0; light.light_energy = 6.5
	root.add_child(light)
	return root


static func _add_mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.albedo_color = col
	return m


static func _build_sparkle_trail() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 36; p.lifetime = 0.40; p.local_coords = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.50
	pm.direction = Vector3(0.0, 0.0, 1.0); pm.spread = 40.0
	pm.initial_velocity_min = 1.5; pm.initial_velocity_max = 4.8
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.25; pm.scale_max = 0.58
	pm.color = Color(1.0, 0.97, 0.68, 1.0)
	pm.anim_speed_min = 1.0; pm.anim_speed_max = 1.0
	p.process_material = pm
	var smat: StandardMaterial3D = _add_mat(Color(1.0, 0.96, 0.72, 0.95))
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	smat.particles_anim_h_frames = 4; smat.particles_anim_v_frames = 4
	smat.vertex_color_use_as_albedo = true
	smat.albedo_texture = load(FIRE_TEX) as Texture2D
	var qm := QuadMesh.new()
	qm.size = Vector2(0.55, 0.55); qm.material = smat
	p.draw_pass_1 = qm
	return p


static func _build_star_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r_out: float = 0.72
	var r_in: float = 0.28
	var depth: float = 0.24
	var pts: Array[Vector3] = []
	for i: int in 10:
		var ang: float = i * TAU / 10.0 - PI * 0.5
		var rad: float = r_out if i % 2 == 0 else r_in
		pts.append(Vector3(cos(ang) * rad, sin(ang) * rad, 0.0))
	var front := Vector3(0.0, 0.0, -depth)
	var back := Vector3(0.0, 0.0, depth)
	for i: int in 10:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[(i + 1) % 10]
		st.add_vertex(front); st.add_vertex(a); st.add_vertex(b)
		st.add_vertex(back); st.add_vertex(b); st.add_vertex(a)
	st.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.96, 0.65)
	mat.metallic = 0.95
	mat.roughness = 0.08
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.90, 0.38)
	mat.emission_energy_multiplier = 7.5
	var mesh: ArrayMesh = st.commit()
	mesh.surface_set_material(0, mat)
	return mesh
