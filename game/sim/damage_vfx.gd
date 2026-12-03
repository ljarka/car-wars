## Progressive 5-stage hull damage presentation (T-012): `CLEAN` > 75%, `LIGHT` <= 75% (dents),
## `SMOKING` <= 60% (wear + grey smoke), `BURNING` <= 30% (char + fire), `WRECKED` 0 HP (`Wreck`).
## Calls `Visual.apply_damage_stage(stage)` and reads optional `DamageAnchor` marker per vehicle.
## Public: `stage`, `wreck`, `flash_left_ms`, `setup`, `teardown`, `smoke_emitting`,
## `fire_emitting`, `sparks_fired`, `Stage`, `HOOD_OFFSET`, `build_emitters`, `build_sparks`.
class_name DamageVfx
extends Node3D

enum Stage { CLEAN, LIGHT, SMOKING, BURNING, WRECKED }

## Chassis-local hood point (forward = -Z).
const HOOD_OFFSET: Vector3 = Vector3(0.0, 0.25, -0.95)
const SMOKE_TEX: String = "res://assets/generated/textures/smoke_flipbook.png"
const FIRE_TEX: String = "res://assets/generated/textures/fire_flipbook.png"
const SPARK_TEX: String = "res://assets/generated/textures/flash.png"
const SCORCH_TEX: String = "res://assets/generated/textures/scorch.png"
const LOW_RATIO: float = 0.5
const GREY: Color = Color(0.42, 0.41, 0.4)
const BLACK: Color = Color(0.07, 0.06, 0.055)
const GREY_SMOKE: Dictionary = {
	"emission_shape": ParticleProcessMaterial.EMISSION_SHAPE_SPHERE, "emission_sphere_radius": 0.25,
	"direction": Vector3(0, 1, 0), "spread": 18.0, "initial_velocity_min": 1.2,
	"initial_velocity_max": 2.2, "gravity": Vector3(0, 1.2, 0), "damping_min": 0.4,
	"damping_max": 0.8, "scale_min": 0.7, "scale_max": 1.4, "angle_min": -180.0,
	"angle_max": 180.0, "anim_speed_min": 1.0, "anim_speed_max": 1.0,
	"ramp": [[0.0, Color(GREY, 0.0)], [0.12, Color(GREY, 0.8)], [1.0, Color(0.72, 0.7, 0.67, 0.0)]],
}
const BLACK_SMOKE: Dictionary = {
	"emission_shape": ParticleProcessMaterial.EMISSION_SHAPE_SPHERE, "emission_sphere_radius": 0.35,
	"direction": Vector3(0, 1, 0), "spread": 14.0, "initial_velocity_min": 1.6,
	"initial_velocity_max": 2.8, "gravity": Vector3(0, 1.8, 0), "damping_min": 0.3,
	"damping_max": 0.6, "scale_min": 0.9, "scale_max": 1.7, "angle_min": -180.0,
	"angle_max": 180.0, "anim_speed_min": 1.0, "anim_speed_max": 1.0,
	"ramp": [[0.0, Color(BLACK, 0.0)], [0.12, Color(BLACK, 0.9)], [1.0, Color(0.25, 0.23, 0.22, 0.0)]],
}
const FLAMES: Dictionary = {
	"emission_shape": ParticleProcessMaterial.EMISSION_SHAPE_SPHERE, "emission_sphere_radius": 0.3,
	"direction": Vector3(0, 1, 0), "spread": 20.0, "initial_velocity_min": 0.8,
	"initial_velocity_max": 1.8, "gravity": Vector3(0, 2.5, 0), "damping_min": 1.0,
	"damping_max": 2.0, "scale_min": 0.35, "scale_max": 0.75, "angle_min": -180.0,
	"angle_max": 180.0, "anim_speed_min": 1.0, "anim_speed_max": 1.0,
}
const SPARKS: Dictionary = {
	"emission_shape": ParticleProcessMaterial.EMISSION_SHAPE_SPHERE, "emission_sphere_radius": 0.15,
	"direction": Vector3(0, 1, 0), "spread": 80.0, "initial_velocity_min": 4.0,
	"initial_velocity_max": 9.0, "gravity": Vector3(0, -12, 0), "scale_min": 0.6, "scale_max": 1.2,
}

var stage: Stage = Stage.CLEAN
var wreck: Wreck = null
var sparks_fired: int = 0

var _car: ChassisPhysics = null
var _hull: DamageHull = null
var _slot: int = 0
var _auth: Node = null
var _grey: GPUParticles3D = null
var _black: GPUParticles3D = null
var _fire: GPUParticles3D = null
var _sparks: GPUParticles3D = null
var _flash_mat: StandardMaterial3D = null
var _wear_mat: StandardMaterial3D = null
var _burn_mat: StandardMaterial3D = null
var _fire_light: OmniLight3D = null
var _flash_until_ms: float = 0.0
var _flash_dur_ms: float = 60.0
var _flash_peak_alpha: float = 0.12
var _flashing: bool = false
var _last_hp: int = -1


func setup(car: ChassisPhysics, hull: DamageHull, slot: int, explosions: ExplosionPool,
		authority: Node = null) -> void:
	teardown()
	_car = car
	_hull = hull
	_slot = slot
	_auth = authority if authority != null else Authority
	name = "DamageVfx_%d" % slot
	if get_parent() == null:
		car.add_child(self)
	var anchor: Node3D = car.get_node_or_null("DamageAnchor") as Node3D
	position = anchor.position if anchor != null else HOOD_OFFSET
	_flash_mat = StandardMaterial3D.new()
	_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_flash_mat.albedo_color = Color(1.0, 0.92, 0.8, 0.12)
	_wear_mat = _damage_overlay(Color(0.06, 0.05, 0.04, 0.65), 0.95, 0.45)
	_burn_mat = _damage_overlay(Color(0.03, 0.025, 0.02, 0.88), 1.0, 0.65)
	_fire_light = OmniLight3D.new()
	_fire_light.light_color = Color(1.0, 0.45, 0.1)
	_fire_light.omni_range = 3.2
	_fire_light.light_energy = 0.0
	_fire_light.visible = false
	_fire_light.position = Vector3(0.0, 0.4, 0.0)
	add_child(_fire_light)
	var emitters: Array[GPUParticles3D] = build_emitters(self)
	_grey = emitters[0]
	_black = emitters[1]
	_fire = emitters[2]
	_sparks = emitters[3]
	_sparks.one_shot = true
	_sparks.explosiveness = 1.0
	wreck = Wreck.new()
	wreck.name = "Wreck_%d" % slot
	car.get_parent().add_child(wreck)
	wreck.setup(car, slot, explosions, _auth)
	_hull.hp_changed.connect(_on_hp_changed)
	_auth.sim_event.connect(_on_sim_event)
	_last_hp = _hull.hp
	_apply_stage(_stage_for(_hull.hp, _hull.max_hp))


func teardown() -> void:
	if _hull != null and is_instance_valid(_hull) and _hull.hp_changed.is_connected(_on_hp_changed):
		_hull.hp_changed.disconnect(_on_hp_changed)
	if _auth != null and is_instance_valid(_auth) and _auth.sim_event.is_connected(_on_sim_event):
		_auth.sim_event.disconnect(_on_sim_event)
	stage = Stage.CLEAN
	_flashing = false
	if _car != null and is_instance_valid(_car) and _car.is_inside_tree():
		_apply_overlay(null)
	if wreck != null and is_instance_valid(wreck):
		wreck.teardown()
		wreck.queue_free()
	wreck = null
	_hull = null
	_auth = null


func _exit_tree() -> void:
	teardown()


func smoke_emitting() -> bool:
	return (_grey != null and _grey.emitting) or (_black != null and _black.emitting)


func fire_emitting() -> bool:
	return _fire != null and _fire.emitting


func flash_left_ms() -> float:
	return maxf(0.0, _flash_until_ms - RealClock.now_ms()) if _flashing else 0.0


func _process(_delta: float) -> void:
	if _fire_light != null and _fire_light.visible:
		_fire_light.light_energy = 1.6 + 0.6 * sin(RealClock.now_ms() * 0.028)
	if not _flashing:
		return
	var left: float = _flash_until_ms - RealClock.now_ms()
	if left <= 0.0:
		_set_flash(false)
	elif _flash_mat != null:
		var t: float = clampf(left / maxf(_flash_dur_ms, 1.0), 0.0, 1.0)
		_flash_mat.albedo_color.a = _flash_peak_alpha * t


func _on_hp_changed(slot: int, hp: int, max_hp: int) -> void:
	if slot != _slot:
		return
	var was_alive: bool = _last_hp != 0
	_last_hp = hp
	var next: Stage = _stage_for(hp, max_hp)
	if next == Stage.WRECKED and was_alive:
		_set_flash(false)
		wreck.trigger()
	elif next != Stage.WRECKED and wreck.active:
		wreck.restore()
	_apply_stage(next)


func _on_sim_event(kind: StringName, data: Dictionary) -> void:
	if kind != &"hit_confirmed" or int(data.get("target", -1)) != _slot:
		return
	if stage != Stage.WRECKED and int(data.get("hp_after", 1)) > 0:
		var dmg: int = int(data.get("dmg", 0))
		_flash_dur_ms = maxf(1.0, float(Tuning.get_int("vfx.hit_flash_ms")))
		_flash_peak_alpha = lerpf(0.08, 0.26, clampf(float(dmg) / 30.0, 0.0, 1.0))
		if _flash_mat != null:
			_flash_mat.albedo_color.a = _flash_peak_alpha
		_flash_until_ms = RealClock.now_ms() + _flash_dur_ms
		_set_flash(true)
	if stage != Stage.WRECKED:
		_sparks.global_position = data.get("pos", global_position) as Vector3
		_sparks.restart()
		sparks_fired += 1


func _stage_for(hp: int, max_hp: int) -> Stage:
	if hp <= 0:
		return Stage.WRECKED
	var share: float = float(hp) / float(maxi(max_hp, 1))
	if share <= Tuning.get_float("vfx.fire_hp_ratio"):
		return Stage.BURNING
	if share <= Tuning.get_float("vfx.smoke_hp_ratio"):
		return Stage.SMOKING
	if share <= Tuning.get_float("vfx.light_hp_ratio"):
		return Stage.LIGHT
	return Stage.CLEAN


func _apply_stage(next: Stage) -> void:
	stage = next
	var ratio: float = LOW_RATIO if Tuning.get_bool("vfx.low_quality") else 1.0
	for p: GPUParticles3D in [_grey, _black, _fire]:
		p.amount_ratio = ratio
	_grey.emitting = next == Stage.SMOKING
	_black.emitting = next == Stage.BURNING or next == Stage.WRECKED
	_fire.emitting = next == Stage.BURNING or next == Stage.WRECKED
	if _fire_light != null:
		_fire_light.visible = _fire.emitting
		_fire_light.light_energy = _fire_light.light_energy if _fire.emitting else 0.0
	if _car != null and is_instance_valid(_car):
		var vis: Node = _car.get_node_or_null("Visual")
		if vis != null and vis.has_method(&"apply_damage_stage"):
			vis.call(&"apply_damage_stage", int(next))
	if not _flashing:
		_apply_overlay(_stage_overlay())


func _set_flash(on: bool) -> void:
	_flashing = on
	_apply_overlay(_flash_mat if on else _stage_overlay())


func _stage_overlay() -> StandardMaterial3D:
	return _wear_mat if stage == Stage.SMOKING else (_burn_mat if stage == Stage.BURNING else null)


func _apply_overlay(mat: Material) -> void:
	if _car == null or not is_instance_valid(_car):
		return
	if wreck != null and wreck.active:
		return
	for mi: MeshInstance3D in Wreck.car_meshes(_car):
		if mi.material_overlay != mat:
			mi.material_overlay = mat


static func _damage_overlay(tint: Color, rough: float, uv_scale: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = tint
	m.albedo_texture = load(SCORCH_TEX) as Texture2D
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * uv_scale
	m.roughness = rough
	m.metallic = 0.0
	return m


## Grey smoke, black smoke, flames, sparks under `parent` (also used by `VfxPrewarm`).
static func build_emitters(parent: Node) -> Array[GPUParticles3D]:
	return [
		_emitter(parent, "GreySmoke", SMOKE_TEX, 1.6, 14, 2.0, GREY_SMOKE, false),
		_emitter(parent, "BlackSmoke", SMOKE_TEX, 1.8, 16, 2.2, BLACK_SMOKE, false),
		_emitter(parent, "Flames", FIRE_TEX, 1.1, 14, 0.7, FLAMES, true),
		_emitter(parent, "Sparks", "", 0.08, 16, 0.5, SPARKS, true),
	]


## A looping spark spray (Crusher jaws, T-013).
static func build_sparks(parent: Node) -> GPUParticles3D:
	return _emitter(parent, "Sparks", "", 0.08, 16, 0.5, SPARKS, true)


static func _emitter(parent: Node, node_name: String, tex_path: String, quad_m: float, amount: int,
		lifetime: float, spec: Dictionary, additive: bool) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = node_name
	p.amount = amount
	p.lifetime = lifetime
	p.emitting = false
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	if tex_path != "":
		mat.albedo_texture = load(tex_path) as Texture2D
		mat.particles_anim_h_frames = 4
		mat.particles_anim_v_frames = 4
		mat.particles_anim_loop = false
	else:
		mat.albedo_texture = load(SPARK_TEX) as Texture2D
		mat.albedo_color = Color(1.6, 1.1, 0.5)
	if additive:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var quad := QuadMesh.new()
	quad.size = Vector2(quad_m, quad_m)
	quad.material = mat
	p.draw_pass_1 = quad
	parent.add_child(p)
	p.process_material = ParticlePresets.build(spec)  # after add_child (4.6.3 leak gotcha)
	return p
