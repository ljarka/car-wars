## Progressive hull damage presentation (specs/game-design.md §4.2, T-012), one per car, a child of
## the car so it follows the interpolated body. Driven only by replicated data, so a Guest shows the
## same as the Host: `DamageHull.hp_changed` (snapshot HP on a Guest) picks the stage, and
## `hit_confirmed` for this slot fires the `vfx.hit_flash_ms` white flash (+ sparks once damaged).
## Stages by HP share: `> vfx.smoke_hp_ratio` clean · `<=` grey hood smoke + impact sparks ·
## `<= vfx.fire_hp_ratio` black smoke + engine flames · `0` Total Wreck (`Wreck`, owned here).
## `vfx.low_quality` halves particle counts. Never mutates gameplay state itself (the `Wreck` pop
## goes through the chassis API on the authority only).
## Public: `stage`, `wreck`, `flash_left_ms()`, `setup(car, hull, slot, explosions, authority)`,
## `teardown()`, `smoke_emitting()`, `fire_emitting()`, `sparks_fired`, `Stage`, `HOOD_OFFSET`,
## `build_emitters(parent)` (static, for `VfxPrewarm`).
class_name DamageVfx
extends Node3D

enum Stage { CLEAN, SMOKING, BURNING, WRECKED }

## Chassis-local hood point (forward = -Z).
const HOOD_OFFSET: Vector3 = Vector3(0.0, 0.25, -0.95)
const SMOKE_TEX: String = "res://assets/generated/textures/smoke_flipbook.png"
const FIRE_TEX: String = "res://assets/generated/textures/fire_flipbook.png"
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
var _flash_until_ms: float = 0.0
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
	position = HOOD_OFFSET
	_flash_mat = StandardMaterial3D.new()
	_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_flash_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.75)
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
	_set_flash(false)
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
	if _flashing and RealClock.now_ms() >= _flash_until_ms:
		_set_flash(false)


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
		_flash_until_ms = RealClock.now_ms() + float(Tuning.get_int("vfx.hit_flash_ms"))
		_set_flash(true)
	var max_hp: int = maxi(_hull.max_hp, 1) if _hull != null else 100
	if float(int(data.get("hp_after", 0))) / float(max_hp) <= Tuning.get_float("vfx.smoke_hp_ratio"):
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
	return Stage.CLEAN


func _apply_stage(next: Stage) -> void:
	stage = next
	var ratio: float = LOW_RATIO if Tuning.get_bool("vfx.low_quality") else 1.0
	for p: GPUParticles3D in [_grey, _black, _fire]:
		p.amount_ratio = ratio
	_grey.emitting = next == Stage.SMOKING
	_black.emitting = next == Stage.BURNING or next == Stage.WRECKED
	_fire.emitting = next == Stage.BURNING or next == Stage.WRECKED


func _set_flash(on: bool) -> void:
	_flashing = on
	if _car == null or not is_instance_valid(_car):
		return
	if wreck != null and wreck.active:
		return
	for mi: MeshInstance3D in Wreck.car_meshes(_car):
		mi.material_overlay = _flash_mat if on else null


## Grey smoke, black smoke, flames, sparks under `parent` (also used by `VfxPrewarm`).
static func build_emitters(parent: Node) -> Array[GPUParticles3D]:
	return [
		_emitter(parent, "GreySmoke", SMOKE_TEX, 2.0, 26, 2.8, GREY_SMOKE, false),
		_emitter(parent, "BlackSmoke", SMOKE_TEX, 2.4, 34, 3.2, BLACK_SMOKE, false),
		_emitter(parent, "Flames", FIRE_TEX, 1.3, 22, 0.8, FLAMES, true),
		_emitter(parent, "Sparks", "", 0.08, 24, 0.5, SPARKS, true),
	]


## A looping spark spray (Crusher jaws, T-013).
static func build_sparks(parent: Node) -> GPUParticles3D:
	return _emitter(parent, "Sparks", "", 0.08, 24, 0.5, SPARKS, true)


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
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	if tex_path != "":
		mat.albedo_texture = load(tex_path) as Texture2D
		mat.particles_anim_h_frames = 4
		mat.particles_anim_v_frames = 4
		mat.particles_anim_loop = false
	else:
		mat.albedo_color = Color(1.6, 1.1, 0.5)
	if additive:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var quad := QuadMesh.new()
	quad.size = Vector2(quad_m, quad_m)
	quad.material = mat
	p.draw_pass_1 = quad
	parent.add_child(p)
	p.process_material = ParticlePresets.build(spec)  # after add_child (4.6.3 leak gotcha)
	return p
