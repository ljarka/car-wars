## Interceptor's Special (`spc:twin_plasma`): twin front-hood plasma emitters (`plasma_emitter.glb`)
## visible while a Special charge is held, firing twin parallel cyan plasma beams straight from the
## emitter lenses (`±weapons.twin_plasma_assist_deg` aim assist) with `twin_plasma_damage` per beam
## + knockback via `apply_external_impulse`; one Heavy Impact slow-mo request per hit activation.
## Authority deals the damage and emits `special_fired`; every peer draws the beams from that event
## (T-014: the Guest sees them too). Public: `REF_ID`, `setup(...)`, `teardown()`, `cancel(why)`,
## `try_activate() -> bool`, `beam_count()`.
class_name TwinPlasmaSpecial
extends Node3D

const REF_ID: String = "spc:twin_plasma"
const BEAM_DURATION_S: float = 0.28
const HIT_MASK: int = 7  # world (1) + vehicles (2) + props (4: barrels, guardrails)
const MUZZLE_LOCAL: Vector3 = Vector3(0.0, 0.089, -0.39)

var _car: ChassisPhysics = null
var _slot: int = 0
var _cars: Array[ChassisPhysics] = []
var _hulls: Array[DamageHull] = []
var _loadout: WeaponLoadout = null
var _auth: Node = null
var _pods: Array[Node3D] = []
var _hide_after_s: float = -1.0
var _beams: Array[Dictionary] = []


func setup(car: ChassisPhysics, slot: int, cars: Array[ChassisPhysics], hulls: Array[DamageHull],
		loadout: WeaponLoadout = null, authority: Node = null) -> void:
	_car = car
	_slot = slot
	_cars = cars
	_hulls = hulls
	_loadout = loadout
	_auth = authority if authority != null else Authority
	_mount_pods()
	if _loadout != null:
		_loadout.loadout_changed.connect(_on_loadout_changed)
	_set_pods_visible(_loadout != null and _loadout.special_charges > 0)
	_auth.sim_event.connect(_on_sim_event)


func teardown() -> void:
	cancel("teardown")
	if _auth != null and is_instance_valid(_auth) and _auth.sim_event.is_connected(_on_sim_event):
		_auth.sim_event.disconnect(_on_sim_event)
	if _loadout != null and is_instance_valid(_loadout) and _loadout.loadout_changed.is_connected(_on_loadout_changed):
		_loadout.loadout_changed.disconnect(_on_loadout_changed)
	_loadout = null
	for p: Node3D in _pods:
		if p != null and is_instance_valid(p):
			p.queue_free()
	_pods.clear()
	_car = null
	_cars.clear()
	_hulls.clear()
	_auth = null


func _mount_pods() -> void:
	if _car == null:
		return
	for mname: String in ["mount_plasma_l", "mount_plasma_r"]:
		var anchor: Node3D = _car.find_child(mname, true, false) as Node3D
		if anchor == null:
			continue
		var pod: Node3D = WeaponBase.load_pod("PlasmaPod_" + mname, "plasma_emitter.glb")
		pod.rotation_degrees.y = 180.0
		pod.scale = Vector3.ONE / 1.1
		anchor.add_child(pod)
		_pods.append(pod)


func _set_pods_visible(vis: bool) -> void:
	for p: Node3D in _pods:
		if p != null and is_instance_valid(p):
			p.visible = vis


func _on_loadout_changed(p_slot: int, _wid: int, _ammo: int, charges: int) -> void:
	if p_slot != _slot:
		return
	if charges > 0:
		_hide_after_s = -1.0
		_set_pods_visible(true)
	elif not _beams.is_empty():
		_hide_after_s = BEAM_DURATION_S + 0.08
	else:
		_hide_after_s = -1.0
		_set_pods_visible(false)


func cancel(_why: String) -> void:
	_hide_after_s = -1.0
	_set_pods_visible(_loadout != null and _loadout.special_charges > 0)
	for b: Dictionary in _beams:
		var node: Node3D = b.get("node") as Node3D
		if node != null and is_instance_valid(node):
			node.queue_free()
	_beams.clear()


func try_activate() -> bool:
	if _car == null or not is_instance_valid(_car) or _auth == null or not _auth.is_authority:
		return false
	var dmg: int = Tuning.get_int("weapons.twin_plasma_damage")
	var knock: float = Tuning.get_float("weapons.twin_plasma_knockback_mps")
	var hit_pos: Vector3 = Vector3.INF
	for ray: Dictionary in _rays():
		var col: Object = ray["collider"]
		var end: Vector3 = ray["end"] as Vector3
		var dir: Vector3 = ray["dir"] as Vector3
		var foe: ChassisPhysics = col as ChassisPhysics
		var foe_slot: int = _cars.find(foe) if foe != null else -1
		if foe_slot >= 0 and foe_slot < _hulls.size() and _hulls[foe_slot].is_alive() \
				and not Teams.are_allies(_slot, foe_slot, _cars.size()):
			_hulls[foe_slot].apply_damage(dmg, REF_ID, end)
			foe.apply_external_impulse((dir * 0.94 + Vector3.UP * 0.08) * (knock * 0.5) * foe.mass)
			hit_pos = foe.global_position
		elif col != null and col.has_method(&"apply_prop_damage"):
			col.call(&"apply_prop_damage", dmg * 2, REF_ID)
	if hit_pos != Vector3.INF:
		SlowMoDirector.request(SlowMoDirector.IMPACT, hit_pos)
	HapticsDirector.play(&"weapon_recoil")
	if not _auth.emit(&"special_fired", {"player_slot": _slot, "special": REF_ID, "pos": _car.global_position}):
		_present()
	return true


func beam_count() -> int:
	return _beams.size()


func _on_sim_event(kind: StringName, data: Dictionary) -> void:
	if kind == &"special_fired" and int(data.get("player_slot", -1)) == _slot \
			and str(data.get("special", "")) == REF_ID:
		_present()


## Beams from this peer's own view of the car (presentation only, never damage).
func _present() -> void:
	for ray: Dictionary in _rays():
		_spawn_beam(ray["start"] as Vector3, ray["end"] as Vector3)


## One ray per emitter lens: `{start, end, dir, collider}` (aim-assisted toward the opponent).
func _rays() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _car == null or not is_instance_valid(_car):
		return out
	var range_m: float = Tuning.get_float("weapons.twin_plasma_range_m")
	var fwd: Vector3 = (-_car.global_basis.z).normalized()
	var right: Vector3 = _car.global_basis.x.normalized()
	var other_slot: int = Teams.aim_target(_slot, _cars, _hulls)
	var foe: ChassisPhysics = _cars[other_slot] if other_slot >= 0 else null
	var aim_dir: Vector3 = fwd
	if foe != null and is_instance_valid(foe):
		var to_foe: Vector3 = (foe.global_position + Vector3.UP * 0.1) - _car.global_position
		if to_foe.length() <= range_m \
				and fwd.angle_to(to_foe.normalized()) <= deg_to_rad(Tuning.get_float("weapons.twin_plasma_assist_deg")):
			aim_dir = to_foe.normalized()
	var starts: Array[Vector3] = []
	for p: Node3D in _pods:
		if p != null and is_instance_valid(p):
			starts.append(p.global_transform * MUZZLE_LOCAL)
	if starts.is_empty():
		for sx: float in [-0.42, 0.42]:
			starts.append(_car.global_position + fwd * 1.45 + right * sx - Vector3.UP * 0.08)
	var space: PhysicsDirectSpaceState3D = _car.get_world_3d().direct_space_state
	for start: Vector3 in starts:
		var q := PhysicsRayQueryParameters3D.create(start, start + aim_dir * range_m, HIT_MASK, [_car.get_rid()])
		q.hit_from_inside = true
		var hit: Dictionary = space.intersect_ray(q)
		out.append({"start": start, "dir": aim_dir, "collider": hit.get("collider"),
			"end": (hit["position"] as Vector3) if not hit.is_empty() else (start + aim_dir * range_m)})
	return out


func _spawn_beam(start: Vector3, end: Vector3) -> void:
	if start.is_equal_approx(end):
		return  # muzzle pressed into a wall or a car: no beam to draw
	var length: float = maxf(0.1, start.distance_to(end))
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.065
	cyl.bottom_radius = 0.085
	cyl.height = length
	cyl.radial_segments = 8
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.25, 0.92, 1.0, 0.95)
	cyl.material = mat
	mi.mesh = cyl
	add_child(mi)
	var mid: Vector3 = (start + end) * 0.5
	var dir: Vector3 = (end - start).normalized()
	var up: Vector3 = Vector3.RIGHT if absf(dir.y) > 0.98 else Vector3.UP
	mi.global_transform = Transform3D(Basis.looking_at(dir, up) * Basis(Vector3.RIGHT, PI * 0.5), mid)
	_beams.append({"node": mi, "mat": mat, "age": 0.0})


func _process(delta: float) -> void:
	if _hide_after_s > 0.0:
		_hide_after_s -= delta
		if _hide_after_s <= 0.0:
			_hide_after_s = -1.0
			_set_pods_visible(_loadout != null and _loadout.special_charges > 0)
	var i: int = _beams.size() - 1
	while i >= 0:
		var b: Dictionary = _beams[i]
		var age: float = float(b["age"]) + delta
		b["age"] = age
		var node: Node3D = b["node"] as Node3D
		var mat: StandardMaterial3D = b["mat"] as StandardMaterial3D
		if age >= BEAM_DURATION_S or node == null or not is_instance_valid(node):
			if node != null and is_instance_valid(node):
				node.queue_free()
			_beams.remove_at(i)
		else:
			var t: float = 1.0 - clampf(age / BEAM_DURATION_S, 0.0, 1.0)
			mat.albedo_color.a = 0.95 * t
			node.scale = Vector3(t, 1.0, t)
		i -= 1
