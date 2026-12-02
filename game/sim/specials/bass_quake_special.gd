## Bruiser's Special (`spc:bass_quake`, Vigilante 8 sonar/quake style): emits a 360-degree sonic
## shockwave from the truck bed subwoofer, damaging and launching nearby cars, detonating nearby
## destructible props, and expanding glowing shockwave rings. Authority applies the damage and
## launch (`weapons.bass_quake_*`) and emits `special_fired`; every peer presents the rings (and the
## local Bruiser driver's haptic thud) from that event, so the Guest sees the quake too.
## Public: `REF_ID`, `setup(...)`, `teardown()`, `cancel(why)`, `try_activate() -> bool`,
## `ring_count()`.
class_name BassQuakeSpecial
extends Node3D

const REF_ID: String = "spc:bass_quake"
const RING_DURATION_S: float = 0.45

var _car: ChassisPhysics = null
var _slot: int = 0
var _cars: Array[ChassisPhysics] = []
var _hulls: Array[DamageHull] = []
var _loadout: WeaponLoadout = null
var _auth: Node = null
var _sub_mat: StandardMaterial3D = null
var _sub_fx: Node3D = null
var _sub_light: OmniLight3D = null
var _sub_halo_mat: StandardMaterial3D = null
var _charged: bool = false
var _pulse: float = 0.0
var _rings: Array[Dictionary] = []


func setup(car: ChassisPhysics, slot: int, cars: Array[ChassisPhysics], hulls: Array[DamageHull],
		loadout: WeaponLoadout = null, authority: Node = null) -> void:
	_car = car
	_slot = slot
	_cars = cars
	_hulls = hulls
	_loadout = loadout
	_auth = authority if authority != null else Authority
	_bind_subwoofer_glow()
	if _loadout != null:
		_loadout.loadout_changed.connect(_on_loadout_changed)
	_set_charged(_loadout != null and _loadout.special_charges > 0)
	_auth.sim_event.connect(_on_sim_event)


func teardown() -> void:
	cancel("teardown")
	if _auth != null and is_instance_valid(_auth) and _auth.sim_event.is_connected(_on_sim_event):
		_auth.sim_event.disconnect(_on_sim_event)
	if _loadout != null and is_instance_valid(_loadout) and _loadout.loadout_changed.is_connected(_on_loadout_changed):
		_loadout.loadout_changed.disconnect(_on_loadout_changed)
	_loadout = null
	if _sub_fx != null and is_instance_valid(_sub_fx):
		_sub_fx.queue_free()
	_sub_fx = null
	_sub_light = null
	_sub_halo_mat = null
	_sub_mat = null
	_charged = false
	_car = null
	_cars.clear()
	_hulls.clear()
	_auth = null


func _bind_subwoofer_glow() -> void:
	if _car == null:
		return
	var stack: Array[Node] = [_car]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi: MeshInstance3D = n as MeshInstance3D
			if mi.mesh != null:
				for i: int in mi.mesh.get_surface_count():
					var src: Material = mi.mesh.surface_get_material(i)
					if src != null and src.resource_name == "sub_glow":
						if _sub_mat == null:
							_sub_mat = StandardMaterial3D.new()
							_sub_mat.metallic = 0.85
							_sub_mat.roughness = 0.25
							_sub_mat.emission_enabled = true
						mi.set_surface_override_material(i, _sub_mat)
		for ch: Node in n.get_children():
			stack.append(ch)
	var model: Node3D = _car.get_node_or_null("Visual/Model") as Node3D
	if model == null or _sub_mat == null:
		return
	_sub_fx = Node3D.new()
	_sub_fx.name = "SubGlowFx"
	_sub_fx.visible = false
	model.add_child(_sub_fx)
	_sub_light = OmniLight3D.new()
	_sub_light.position = Vector3(0.0, 1.28, -1.36)
	_sub_light.light_color = Color(1.0, 0.14, 0.06)
	_sub_light.omni_range = 4.5
	_sub_light.light_energy = 4.0
	_sub_fx.add_child(_sub_light)
	_sub_halo_mat = StandardMaterial3D.new()
	_sub_halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_sub_halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_sub_halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_sub_halo_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_sub_halo_mat.albedo_color = Color(1.0, 0.18, 0.08, 0.55)
	for sx: float in [-0.26, 0.26]:
		var halo := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.14
		tm.outer_radius = 0.24
		tm.rings = 24
		tm.ring_segments = 8
		tm.material = _sub_halo_mat
		halo.mesh = tm
		halo.position = Vector3(sx, 1.26, -1.245)
		halo.rotation_degrees.x = 90.0
		_sub_fx.add_child(halo)


func _on_loadout_changed(p_slot: int, _wid: int, _ammo: int, charges: int) -> void:
	if p_slot == _slot:
		_set_charged(charges > 0)


func _set_charged(on: bool) -> void:
	_charged = on
	if _sub_fx != null and is_instance_valid(_sub_fx):
		_sub_fx.visible = on
	if _sub_mat == null:
		return
	if on:
		_sub_mat.metallic = 0.0
		_sub_mat.roughness = 0.12
		_sub_mat.albedo_color = Color(1.0, 0.42, 0.28)
		_sub_mat.emission = Color(1.0, 0.12, 0.04)
		_sub_mat.emission_energy_multiplier = 9.5
	else:
		_sub_mat.metallic = 0.85
		_sub_mat.roughness = 0.25
		_sub_mat.albedo_color = Color(0.55, 0.56, 0.58)
		_sub_mat.emission = Color(0.0, 0.0, 0.0)
		_sub_mat.emission_energy_multiplier = 0.0


func cancel(_why: String) -> void:
	for r: Dictionary in _rings:
		var node: Node3D = r.get("node") as Node3D
		if node != null and is_instance_valid(node):
			node.queue_free()
	_rings.clear()


func try_activate() -> bool:
	if _car == null or not is_instance_valid(_car) or _auth == null or not _auth.is_authority:
		return false
	var center: Vector3 = _car.global_position
	var radius: float = Tuning.get_float("weapons.bass_quake_radius_m")
	var max_damage: int = Tuning.get_int("weapons.bass_quake_damage")
	var max_impulse: float = Tuning.get_float("weapons.bass_quake_impulse")
	var min_falloff: float = Tuning.get_float("weapons.bass_quake_min_falloff")
	var full_r: float = minf(Tuning.get_float("weapons.bass_quake_full_radius_m"), radius - 0.01)
	var hit_pos: Vector3 = Vector3.INF
	for i: int in _cars.size():
		if i == _slot:
			continue
		var foe: ChassisPhysics = _cars[i]
		if foe == null or not is_instance_valid(foe):
			continue
		var diff: Vector3 = foe.global_position - center
		var dist: float = diff.length()
		if dist > radius:
			continue
		var falloff: float = DestructibleProp.blast_falloff(maxf(0.0, dist - full_r), radius - full_r, min_falloff)
		if i < _hulls.size() and _hulls[i] != null and _hulls[i].is_alive():
			if _hulls[i].apply_damage(int(round(float(max_damage) * falloff)), REF_ID, foe.global_position) > 0:
				hit_pos = foe.global_position
		foe.apply_external_impulse(DestructibleProp.blast_velocity(diff, max_impulse * falloff) * foe.mass)
	for node: Node in get_tree().get_nodes_in_group(&"destructible_props"):  # props contract (sim/AGENTS.md)
		var prop: Node3D = node as Node3D
		if prop != null and prop.has_method(&"apply_prop_damage") and prop.global_position.distance_to(center) <= radius:
			prop.call(&"apply_prop_damage", max_damage, REF_ID)  # a Guest-world prop ignores it (not authority)
	if hit_pos != Vector3.INF:
		SlowMoDirector.request(SlowMoDirector.IMPACT, hit_pos)
	if not _auth.emit(&"special_fired", {"player_slot": _slot, "special": REF_ID, "pos": center}):
		_present(center)
	return true


func ring_count() -> int:
	return _rings.size()


func _on_sim_event(kind: StringName, data: Dictionary) -> void:
	if kind == &"special_fired" and int(data.get("player_slot", -1)) == _slot \
			and str(data.get("special", "")) == REF_ID:
		_present(data.get("pos", Vector3.ZERO) as Vector3)


## Shockwave rings at `center` (every peer) + the haptic thud on the Bruiser driver's own device.
func _present(center: Vector3) -> void:
	_spawn_ring(center + Vector3.UP * 0.35, Color(1.0, 0.72, 0.18, 0.9), 0.0)
	_spawn_ring(center + Vector3.UP * 0.65, Color(1.0, 0.45, 0.10, 0.75), -0.08)
	if _auth != null and int(_auth.get(&"local_slot")) == _slot:
		HapticsDirector.play(&"ram_thud")


func _spawn_ring(pos: Vector3, color: Color, age_start: float) -> void:
	var mi := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.85
	torus.outer_radius = 1.0
	torus.rings = 24
	torus.ring_segments = 8
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	torus.material = mat
	mi.mesh = torus
	add_child(mi)
	mi.global_position = pos
	mi.scale = Vector3(0.5, 0.3, 0.5)
	_rings.append({"node": mi, "mat": mat, "age": age_start, "base_alpha": color.a})


func _process(delta: float) -> void:
	if _charged and _sub_mat != null:
		_pulse += delta
		var wave: float = 0.5 + 0.5 * sin(_pulse * 7.5)
		_sub_mat.emission_energy_multiplier = lerpf(7.0, 12.5, wave)
		if _sub_light != null and is_instance_valid(_sub_light):
			_sub_light.light_energy = lerpf(2.8, 5.8, wave)
		if _sub_halo_mat != null:
			_sub_halo_mat.albedo_color.a = lerpf(0.35, 0.72, wave)
	var i: int = _rings.size() - 1
	while i >= 0:
		var r: Dictionary = _rings[i]
		var age: float = float(r["age"]) + delta
		r["age"] = age
		var node: Node3D = r["node"] as Node3D
		var mat: StandardMaterial3D = r["mat"] as StandardMaterial3D
		if age >= RING_DURATION_S or node == null or not is_instance_valid(node):
			if node != null and is_instance_valid(node):
				node.queue_free()
			_rings.remove_at(i)
		elif age >= 0.0:
			var t: float = clampf(age / RING_DURATION_S, 0.0, 1.0)
			var rad: float = lerpf(1.2, Tuning.get_float("weapons.bass_quake_radius_m"), t)
			node.scale = Vector3(rad, 0.25 + 0.35 * (1.0 - t), rad)
			mat.albedo_color.a = float(r["base_alpha"]) * (1.0 - t)
		i -= 1
