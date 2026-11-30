## Layered barrel-style explosion (T-007c, ADR 0016 item 2): flash (light + additive sprite) ->
## fireball -> smoke -> debris -> scorch decal that fades out, then the node frees itself. Timing
## on real time so slow-mo stretches the simulation, not the presentation spacing. Low preset
## (`vfx.low_quality`) halves particle counts. Public: `play()`, signal `finished`.
## Usage: `var e = preload(SCENE).instantiate(); parent.add_child(e); e.global_position = p; e.play()`.
class_name Explosion
extends Node3D

signal finished

const SCENE: String = "res://sim/vfx/explosion.tscn"
const FLASH_S: float = 0.18
const SMOKE_DELAY_S: float = 0.08
const SCORCH_ALPHA: float = 0.9
const SCORCH_IN_S: float = 0.1
const SCORCH_HOLD_S: float = 5.0
const SCORCH_OUT_S: float = 2.0
const LOW_AMOUNT_RATIO: float = 0.5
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
	"direction": Vector3(0, 1, 0), "spread": 55.0, "initial_velocity_min": 6.0,
	"initial_velocity_max": 12.0, "angular_velocity_min": -540.0, "angular_velocity_max": 540.0,
	"gravity": Vector3(0, -9.8, 0), "scale_min": 0.5, "scale_max": 1.3,
}

@onready var _light: OmniLight3D = $FlashLight
@onready var _flash: MeshInstance3D = $Flash
@onready var _fire: GPUParticles3D = $Fireball
@onready var _smoke: GPUParticles3D = $Smoke
@onready var _debris: GPUParticles3D = $Debris
@onready var _scorch: Decal = $Scorch


func _ready() -> void:
	_flash.scale = Vector3.ZERO
	_fire.process_material = ParticlePresets.build(FIRE)
	_smoke.process_material = ParticlePresets.build(SMOKE)
	_debris.process_material = ParticlePresets.build(DEBRIS)


func play() -> void:
	var ratio: float = LOW_AMOUNT_RATIO if Tuning.get_bool("vfx.low_quality") else 1.0
	for p: GPUParticles3D in [_fire, _smoke, _debris]:
		p.amount_ratio = ratio
	_fire.restart()
	_debris.restart()
	var t: Tween = create_tween().set_ignore_time_scale(true)
	_light.light_energy = Tuning.get_float("vfx.explosion_flash_energy")
	t.parallel().tween_property(_light, "light_energy", 0.0, FLASH_S * 2.0)
	t.parallel().tween_property(_flash, "scale", Vector3.ONE, FLASH_S * 0.4)
	t.parallel().tween_property(_flash, "scale", Vector3.ZERO, FLASH_S * 0.6).set_delay(FLASH_S * 0.4)
	t.parallel().tween_callback(_smoke.restart).set_delay(SMOKE_DELAY_S)
	t.parallel().tween_property(_scorch, "modulate:a", SCORCH_ALPHA, SCORCH_IN_S)
	t.tween_interval(SCORCH_HOLD_S)
	t.tween_property(_scorch, "modulate:a", 0.0, SCORCH_OUT_S)
	t.tween_callback(func() -> void:
		finished.emit()
		queue_free())
