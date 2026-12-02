## Ordnance presentation (T-011, ADR 0015): listens to `sim_event` only, so Solo, Host and Guest
## look the same. `weapon_fired` of `wpn:sky_mortar` -> `MortarWarningRing` on `target_pos`
## (shown `sky_mortar_warning_s` before impact); `projectile_exploded` -> `Explosion` (a Guest gets
## it at the interpolation playhead, never before the shell arrives) and clears that shell's ring.
## Public: `setup(authority := null)`, `teardown()`, `ring_node(proj_id) -> MortarWarningRing`,
## `explosions_presented`, signal `explosion_presented(proj_id, type, pos)`.
class_name OrdnanceFx
extends Node3D

signal explosion_presented(proj_id: int, type: int, pos: Vector3)

const SMALL_BLAST_SCALE: float = 0.55
const SMOKE_TEX: String = "res://assets/generated/textures/smoke_flipbook.png"
const FLASH_LIFE_S: float = 0.48

var explosions_presented: int = 0

var _rings: Dictionary = {}  # proj_id -> MortarWarningRing
var _flashes: Array[Dictionary] = []
var _auth: Node = null


func setup(authority: Node = null) -> void:
	teardown()
	_auth = authority if authority != null else Authority
	_auth.sim_event.connect(_on_sim_event)


func teardown() -> void:
	if _auth != null and is_instance_valid(_auth) and _auth.sim_event.is_connected(_on_sim_event):
		_auth.sim_event.disconnect(_on_sim_event)
	_auth = null
	for ring: Variant in _rings.values():
		if is_instance_valid(ring):
			(ring as Node).queue_free()
	_rings.clear()
	for f: Dictionary in _flashes:
		var n: Node = f.get("node") as Node
		if n != null and is_instance_valid(n):
			n.queue_free()
	_flashes.clear()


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
	var i: int = _flashes.size() - 1
	while i >= 0:
		var f: Dictionary = _flashes[i]
		var left: float = float(f["left"]) - delta
		f["left"] = left
		var root: Node3D = f["node"] as Node3D
		if left <= 0.0 or not is_instance_valid(root):
			if is_instance_valid(root):
				root.queue_free()
			_flashes.remove_at(i)
		else:
			var t: float = clampf((left - (FLASH_LIFE_S - 0.16)) / 0.16, 0.0, 1.0)
			var orb: Node3D = f["orb"] as Node3D
			if orb != null and is_instance_valid(orb):
				orb.visible = t > 0.0
				orb.scale = Vector3.ONE * maxf(0.15, t * 1.35)
			var light: OmniLight3D = f["light"] as OmniLight3D
			if light != null and is_instance_valid(light):
				light.light_energy = 6.5 * t
		i -= 1


func _spawn_mortar_muzzle_flash(origin: Vector3) -> void:
	var root := Node3D.new()
	add_child(root)
	root.global_position = origin
	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.42; sm.height = 0.84; sm.radial_segments = 12; sm.rings = 6
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(1.0, 0.78, 0.25, 0.92)
	sm.material = mat
	orb.mesh = sm
	root.add_child(orb)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.68, 0.22)
	light.omni_range = 7.5
	light.light_energy = 6.5
	root.add_child(light)
	var puff := GPUParticles3D.new()
	puff.amount = 14; puff.lifetime = 0.42; puff.one_shot = true; puff.explosiveness = 0.9
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP; pm.spread = 38.0
	pm.initial_velocity_min = 2.0; pm.initial_velocity_max = 5.5
	pm.gravity = Vector3(0.0, 1.2, 0.0)
	pm.scale_min = 0.45; pm.scale_max = 1.05
	pm.anim_speed_min = 1.0; pm.anim_speed_max = 1.0
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	smat.particles_anim_h_frames = 4; smat.particles_anim_v_frames = 4
	smat.albedo_color = Color(0.88, 0.82, 0.72, 0.72)
	smat.albedo_texture = load(SMOKE_TEX) as Texture2D
	var qm := QuadMesh.new()
	qm.size = Vector2(0.75, 0.75); qm.material = smat
	puff.draw_pass_1 = qm
	root.add_child(puff)
	puff.process_material = pm  # set in-tree (4.6.3 particle-shader leak)
	puff.emitting = true
	_flashes.append({"node": root, "orb": orb, "light": light, "left": FLASH_LIFE_S})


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
	var boom: Node3D = (load(Explosion.SCENE) as PackedScene).instantiate() as Node3D
	add_child(boom)
	boom.global_position = pos
	if type == WeaponRegistry.PROJ_ROCKET:
		boom.scale = Vector3.ONE * SMALL_BLAST_SCALE
	boom.call("play")
	explosions_presented += 1
	explosion_presented.emit(proj_id, type, pos)
