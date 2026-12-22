## Layered barrel-style explosion (T-007c, ADR 0016 item 2): flash (light + additive sprite) ->
## shockwave ring (T-012) -> fireball -> smoke -> debris -> ground scorch quad that fades out, then
## the node frees itself (or, with `pooled`, hides for reuse by `ExplosionPool`). Timing on real
## time so slow-mo stretches the simulation, not the presentation spacing. Low preset
## (`vfx.low_quality`) halves particle counts. Public: `play(size = 1.0)`, `mute_light()`,
## `pooled`, `busy`, signal `finished`.
## Usage: `var e = preload(SCENE).instantiate(); parent.add_child(e); e.global_position = p; e.play()`.
class_name Explosion
extends Node3D

signal finished

## Built once and shared: per-instance materials leak a particle shader at exit (Godot 4.8).
static var _materials: Array[ParticleProcessMaterial] = []

const SCENE: String = "res://sim/vfx/explosion.tscn"
const FLASH_S: float = 0.18
const SMOKE_DELAY_S: float = 0.08
const SCORCH_ALPHA: float = 0.9
const SCORCH_IN_S: float = 0.1
const SCORCH_HOLD_S: float = 5.0
const SCORCH_OUT_S: float = 2.0
const LOW_AMOUNT_RATIO: float = 0.5
const SHOCK_RADIUS_M: float = 5.0
const SHOCK_S: float = 0.35
const SHOCK_FLAT: float = 0.12
const FIRE: Dictionary = {
	"emission_shape": ParticleProcessMaterial.EMISSION_SHAPE_SPHERE, "emission_sphere_radius": 0.6,
	"direction": Vector3(0, 1, 0), "spread": 75.0, "initial_velocity_min": 2.5,
	"initial_velocity_max": 6.0, "gravity": Vector3(0, 2, 0), "damping_min": 3.0,
	"damping_max": 5.0, "scale_min": 1.3, "scale_max": 2.3, "angle_min": -180.0,
	"angle_max": 180.0, "anim_speed_min": 1.0, "anim_speed_max": 1.0,
}
const SMOKE_TINT: Color = Color(0.22, 0.2, 0.18)
const SMOKE: Dictionary = {
	"emission_shape": ParticleProcessMaterial.EMISSION_SHAPE_SPHERE, "emission_sphere_radius": 1.0,
	"direction": Vector3(0, 1, 0), "spread": 60.0, "initial_velocity_min": 1.0,
	"initial_velocity_max": 3.0, "gravity": Vector3(0, 1.4, 0), "damping_min": 0.8,
	"damping_max": 1.5, "scale_min": 1.2, "scale_max": 2.0, "angle_min": -180.0,
	"angle_max": 180.0, "anim_speed_min": 1.0, "anim_speed_max": 1.0,
	"ramp": [[0.0, Color(SMOKE_TINT, 0.0)], [0.2, Color(SMOKE_TINT, 0.85)],
		[1.0, Color(0.42, 0.4, 0.38, 0.0)]],
}
const DEBRIS: Dictionary = {
	"emission_shape": ParticleProcessMaterial.EMISSION_SHAPE_SPHERE, "emission_sphere_radius": 0.4,
	"direction": Vector3(0, 1, 0), "spread": 65.0, "initial_velocity_min": 6.0,
	"initial_velocity_max": 13.0, "angular_velocity_min": -640.0, "angular_velocity_max": 640.0,
	"gravity": Vector3(0, -11.0, 0), "scale_min": 0.35, "scale_max": 0.85,
}

@onready var _light: OmniLight3D = $FlashLight
@onready var _flash: MeshInstance3D = $Flash
@onready var _fire: GPUParticles3D = $Fireball
@onready var _smoke: GPUParticles3D = $Smoke
@onready var _debris: GPUParticles3D = $Debris
@onready var _scorch: MeshInstance3D = $Scorch
@onready var _shock: MeshInstance3D = $Shockwave

## Reused by `ExplosionPool`: hides instead of freeing when done.
var pooled: bool = false
## Playing right now (a pool skips busy instances).
var busy: bool = false
var _tween: Tween = null
var _flash_tween: Tween = null
var _light_tween: Tween = null
var _shock_mat: StandardMaterial3D = null
var _scorch_mat: StandardMaterial3D = null


func _ready() -> void:
	_flash.scale = Vector3.ZERO
	_light.visible = false
	if _materials.is_empty():
		_materials = [ParticlePresets.build(FIRE), ParticlePresets.build(SMOKE),
			ParticlePresets.build(DEBRIS)]
	_fire.process_material = _materials[0]
	_smoke.process_material = _materials[1]
	_debris.process_material = _materials[2]
	_shock_mat = (_shock.mesh.surface_get_material(0) as StandardMaterial3D).duplicate() as StandardMaterial3D
	_shock.material_override = _shock_mat
	_scorch_mat = (_scorch.mesh.surface_get_material(0) as StandardMaterial3D).duplicate() as StandardMaterial3D
	_scorch.material_override = _scorch_mat


func mute_light() -> void:
	if _light_tween != null and _light_tween.is_valid():
		_light_tween.kill()
	_light.light_energy = 0.0
	_light.visible = false


func play(size: float = 1.0) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	mute_light()
	busy = true
	visible = true
	scale = Vector3.ONE * maxf(size, 0.1)
	_place_scorch()
	_scorch.visible = true
	_scorch_mat.albedo_color.a = 0.0
	var ratio: float = LOW_AMOUNT_RATIO if Tuning.get_bool("vfx.low_quality") else 1.0
	for p: GPUParticles3D in [_fire, _smoke, _debris]:
		p.amount_ratio = ratio
	_fire.restart()
	_debris.restart()
	_shock.visible = true
	_shock.scale = Vector3(0.2, SHOCK_FLAT, 0.2)
	_shock_mat.albedo_color.a = 0.6
	_flash.visible = true
	_flash.scale = Vector3.ZERO
	_flash_tween = create_tween().set_ignore_time_scale(true)
	_flash_tween.tween_property(_flash, "scale", Vector3.ONE, FLASH_S * 0.35)
	_flash_tween.tween_property(_flash, "scale", Vector3.ZERO, FLASH_S * 0.65)
	_flash_tween.tween_callback(func() -> void: _flash.visible = false)
	var energy: float = Tuning.get_float("vfx.explosion_flash_energy")
	if energy > 0.0:
		_light.visible = true
		_light.light_energy = energy
		_light_tween = create_tween().set_ignore_time_scale(true)
		_light_tween.tween_property(_light, "light_energy", 0.0, FLASH_S * 2.0)
		_light_tween.tween_callback(func() -> void: _light.visible = false)
	var t: Tween = create_tween().set_ignore_time_scale(true)
	_tween = t
	t.parallel().tween_property(_shock, "scale", Vector3(SHOCK_RADIUS_M, SHOCK_FLAT, SHOCK_RADIUS_M), SHOCK_S) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(_shock_mat, "albedo_color:a", 0.0, SHOCK_S).set_ease(Tween.EASE_IN)
	t.parallel().tween_callback(_smoke.restart).set_delay(SMOKE_DELAY_S)
	t.parallel().tween_property(_scorch_mat, "albedo_color:a", SCORCH_ALPHA, SCORCH_IN_S)
	t.tween_interval(SCORCH_HOLD_S)
	t.tween_property(_scorch_mat, "albedo_color:a", 0.0, SCORCH_OUT_S)
	t.tween_callback(_done)


func _place_scorch() -> void:
	_scorch.position = Vector3(0.0, 0.04, 0.0)
	_scorch.basis = Basis.IDENTITY
	var w: World3D = get_world_3d()
	if w == null or w.direct_space_state == null:
		return
	var q := PhysicsRayQueryParameters3D.create(
			global_position + Vector3.UP * 0.6, global_position - Vector3.UP * 2.5, 1)
	var hit: Dictionary = w.direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return
	var n: Vector3 = (hit["normal"] as Vector3).normalized()
	_scorch.global_position = (hit["position"] as Vector3) + n * 0.04
	if absf(n.dot(Vector3.UP)) < 0.999:
		var x: Vector3 = Vector3.FORWARD.cross(n).normalized()
		_scorch.global_basis = Basis(x, n, n.cross(x)).scaled(scale)


func _done() -> void:
	busy = false
	mute_light()
	_shock.visible = false
	_flash.visible = false
	_scorch.visible = false
	finished.emit()
	if pooled:
		visible = false
	else:
		queue_free()
