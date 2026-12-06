## Ordnance presentation (T-011, ADR 0015): listens to `sim_event` only, so Solo, Host and Guest
## look the same. `weapon_fired` of `wpn:sky_mortar` -> `MortarWarningRing` on `target_pos`
## (shown `sky_mortar_warning_s` before impact); `projectile_exploded` -> `Explosion` (a Guest gets
## it at the interpolation playhead, never before the shell arrives) and clears that shell's ring.
## Blasts come from `explosions` (the rig's `ExplosionPool`, T-013b) when set: a fresh `Explosion`
## per shell builds three new particle process materials mid-fight (hitch on phones, and on 4.6.3
## headless one particle shader leaks at exit). Without a pool it instantiates one per blast.
## Public: `setup(authority := null)`, `teardown()`, `ring_node(proj_id) -> MortarWarningRing`,
## `explosions`, `explosions_presented`, signal `explosion_presented(proj_id, type, pos)`.
class_name OrdnanceFx
extends Node3D

signal explosion_presented(proj_id: int, type: int, pos: Vector3)

const SMALL_BLAST_SCALE: float = 0.55
const SMOKE_TEX: String = "res://assets/generated/textures/smoke_flipbook.png"
const FLASH_LIFE_S: float = 0.36
const FLASH_POOL_SIZE: int = 2

var explosions_presented: int = 0
var explosions: ExplosionPool = null

var _rings: Dictionary = {}  # proj_id -> MortarWarningRing
var _flash_pool: Array[Dictionary] = []
var _flash_next: int = 0
var _auth: Node = null


func setup(authority: Node = null) -> void:
	teardown()
	_auth = authority if authority != null else Authority
	_auth.sim_event.connect(_on_sim_event)
	if is_inside_tree():
		_ensure_flash_pool()


func teardown() -> void:
	if _auth != null and is_instance_valid(_auth) and _auth.sim_event.is_connected(_on_sim_event):
		_auth.sim_event.disconnect(_on_sim_event)
	_auth = null
	for ring: Variant in _rings.values():
		if is_instance_valid(ring):
			(ring as Node).queue_free()
	_rings.clear()
	for f: Dictionary in _flash_pool:
		var n: Node = f.get("node") as Node
		if n != null and is_instance_valid(n):
			n.queue_free()
	_flash_pool.clear()
	_flash_next = 0


func _exit_tree() -> void:
	teardown()


func ring_node(proj_id: int) -> MortarWarningRing:
	var r: Variant = _rings.get(proj_id, null)
	return r as MortarWarningRing if is_instance_valid(r) else null


func _on_sim_event(kind: StringName, data: Dictionary) -> void:
	if kind == &"weapon_fired" and int(data.get("weapon_id", 0)) == WeaponRegistry.SKY_MORTAR:
		_spawn_ring(int(data["proj_id"]), data["target_pos"] as Vector3)
		if data.has("origin"):
			_spawn_mortar_muzzle_flash(data["origin"] as Vector3)
	elif kind == &"projectile_exploded":
		_present_blast(int(data["proj_id"]), int(data["type"]), data["pos"] as Vector3)


func _process(delta: float) -> void:
	for f: Dictionary in _flash_pool:
		var left: float = float(f["left"])
		if left <= 0.0:
			continue
		left -= delta
		f["left"] = left
		var root: Node3D = f["node"] as Node3D
		if left <= 0.0:
			root.visible = false
			continue
		var t: float = clampf((left - (FLASH_LIFE_S - 0.12)) / 0.12, 0.0, 1.0)
		var orb: Node3D = f["orb"] as Node3D
		orb.visible = t > 0.0
		orb.scale = Vector3.ONE * maxf(0.15, t * 1.05)


func _ensure_flash_pool() -> void:
	if not _flash_pool.is_empty():
		return
	var sm := SphereMesh.new()
	sm.radius = 0.20
	sm.height = 0.40
	sm.radial_segments = 10
	sm.rings = 5
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(1.0, 0.78, 0.25, 0.88)
	sm.material = mat
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 32.0
	pm.initial_velocity_min = 1.2
	pm.initial_velocity_max = 3.2
	pm.gravity = Vector3(0.0, 0.8, 0.0)
	pm.scale_min = 0.25
	pm.scale_max = 0.55
	pm.anim_speed_min = 1.0
	pm.anim_speed_max = 1.0
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	smat.particles_anim_h_frames = 4
	smat.particles_anim_v_frames = 4
	smat.albedo_color = Color(0.88, 0.82, 0.72, 0.65)
	smat.albedo_texture = load(SMOKE_TEX) as Texture2D
	var qm := QuadMesh.new()
	qm.size = Vector2(0.42, 0.42)
	qm.material = smat
	for _i: int in FLASH_POOL_SIZE:
		var root := Node3D.new()
		root.visible = false
		add_child(root)
		var orb := MeshInstance3D.new()
		orb.mesh = sm
		orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(orb)
		var puff := GPUParticles3D.new()
		puff.amount = 6
		puff.lifetime = 0.30
		puff.one_shot = true
		puff.explosiveness = 0.9
		puff.emitting = false
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff.draw_pass_1 = qm
		root.add_child(puff)
		puff.process_material = pm  # set in-tree (4.6.3 particle-shader leak)
		_flash_pool.append({"node": root, "orb": orb, "puff": puff, "left": 0.0})


func _spawn_mortar_muzzle_flash(origin: Vector3) -> void:
	_ensure_flash_pool()
	var f: Dictionary = _flash_pool[_flash_next % _flash_pool.size()]
	_flash_next += 1
	var root: Node3D = f["node"] as Node3D
	root.global_position = origin
	root.reset_physics_interpolation()
	root.visible = true
	var orb: Node3D = f["orb"] as Node3D
	orb.visible = true
	orb.scale = Vector3.ONE * 1.05
	(f["puff"] as GPUParticles3D).restart()
	f["left"] = FLASH_LIFE_S


func _spawn_ring(proj_id: int, pos: Vector3) -> void:
	var flight: float = Tuning.get_float("weapons.sky_mortar_flight_s")
	var ring: MortarWarningRing = (load(MortarWarningRing.SCENE) as PackedScene).instantiate() \
			as MortarWarningRing
	add_child(ring)
	ring.global_position = pos
	ring.setup(flight - Tuning.get_float("weapons.sky_mortar_warning_s"), flight,
			Tuning.get_float("weapons.sky_mortar_blast_radius_m"))
	_rings[proj_id] = ring


func _present_blast(proj_id: int, type: int, pos: Vector3) -> void:
	var ring: MortarWarningRing = ring_node(proj_id)
	if ring != null:
		ring.finish()
	_rings.erase(proj_id)
	var size: float = SMALL_BLAST_SCALE if type == WeaponRegistry.PROJ_ROCKET else 1.0
	if explosions != null and is_instance_valid(explosions):
		explosions.spawn(pos, size)
	else:
		var boom: Explosion = (load(Explosion.SCENE) as PackedScene).instantiate() as Explosion
		add_child(boom)
		boom.global_position = pos
		boom.play(size)
	explosions_presented += 1
	explosion_presented.emit(proj_id, type, pos)
