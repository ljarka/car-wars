## Applies the shared look to an arena (ADR 0016 item 1): duplicates `world_environment_base.tres`,
## recolours sky / fog / ambient from a `LookPalette`, sets the `look_*` global shader uniforms
## read by `world_surface.gdshader`, and creates the one shadowed sun. `vfx.sun_shadows`
## and `vfx.glow` switch them (Settings -> Graphics). Arena scenes contain one `ArenaLook` node.
## The sky is `look_sky.gdshader` (procedural gradient + optional painted horizon panorama from
## `LookPalette.skyline`, T-038; drifting cloud layer from `LookPalette.clouds`, T-040). Public:
## `base_environment`, `palette`, `apply(palette)`, `environment`, `sky_material`, `sun`,
## `cloud_offset`, `globals` (the global shader values last set).
class_name ArenaLook
extends Node

@export var base_environment: Environment
@export var palette: LookPalette

## Sun shadow reach (covers an 80 m arena from the chase camera).
const SHADOW_DISTANCE_M: float = 80.0
## Split 0 reach (~24 m) keeps the car and its low-sun shadow inside the near cascade at any orbit.
const SHADOW_SPLIT_1: float = 0.3
const SHADOW_NORMAL_BIAS: float = 1.0
const SHADOW_FADE_START: float = 0.85
## Phones (T-038): the shadow pass was the biggest GPU cost in Warsaw (141 shadow draw calls,
## ~9 ms). One cascade over a shorter reach draws every caster once instead of twice.
const MOBILE_SHADOW_DISTANCE_M: float = 55.0

const SKY_SHADER: Shader = preload("res://assets/look/look_sky.gdshader")

var environment: Environment
## The arena's sky material (`look_sky.gdshader`, T-038).
var sky_material: ShaderMaterial
## Current cloud drift (texture units, 0..1), T-040.
var cloud_offset: Vector2 = Vector2.ZERO
var globals: Dictionary = {}
var sun: DirectionalLight3D
var _world: WorldEnvironment


func _ready() -> void:
	environment = base_environment.duplicate(true) as Environment
	var proc: ProceduralSkyMaterial = environment.sky.sky_material as ProceduralSkyMaterial
	sky_material = ShaderMaterial.new()
	sky_material.shader = SKY_SHADER
	if proc != null:
		sky_material.set_shader_parameter(&"sky_curve", proc.sky_curve)
		sky_material.set_shader_parameter(&"ground_curve", proc.ground_curve)
		sky_material.set_shader_parameter(&"sun_angle_max", deg_to_rad(proc.sun_angle_max))
		sky_material.set_shader_parameter(&"sun_curve", proc.sun_curve)
	environment.sky.sky_material = sky_material
	_world = WorldEnvironment.new()
	_world.environment = environment
	add_child(_world)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	if _mobile():
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = MOBILE_SHADOW_DISTANCE_M
	else:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = SHADOW_DISTANCE_M
	sun.directional_shadow_split_1 = SHADOW_SPLIT_1
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_fade_start = SHADOW_FADE_START
	sun.shadow_normal_bias = SHADOW_NORMAL_BIAS
	add_child(sun)
	apply(palette)
	Tuning.tuning_changed.connect(_on_tuning_changed)


func apply(p: LookPalette) -> void:
	palette = p
	sky_material.set_shader_parameter(&"sky_top_color", p.sky_top)
	sky_material.set_shader_parameter(&"sky_horizon_color", p.sky_horizon)
	sky_material.set_shader_parameter(&"ground_horizon_color", p.ground_horizon)
	sky_material.set_shader_parameter(&"ground_bottom_color", p.ground_bottom)
	sky_material.set_shader_parameter(&"skyline_enabled", p.skyline != null)
	sky_material.set_shader_parameter(&"skyline", p.skyline)
	sky_material.set_shader_parameter(&"skyline_base", deg_to_rad(p.skyline_base_deg))
	sky_material.set_shader_parameter(&"skyline_span", deg_to_rad(p.skyline_span_deg))
	sky_material.set_shader_parameter(&"skyline_turn", p.skyline_turn)
	sky_material.set_shader_parameter(&"skyline_haze", p.skyline_haze)
	sky_material.set_shader_parameter(&"skyline_haze_color", p.fog_color)
	sky_material.set_shader_parameter(&"clouds_enabled", p.clouds != null)
	sky_material.set_shader_parameter(&"clouds", p.clouds)
	sky_material.set_shader_parameter(&"clouds_scale", p.clouds_scale)
	sky_material.set_shader_parameter(&"clouds_opacity", p.clouds_opacity)
	sky_material.set_shader_parameter(&"clouds_lit_color", p.clouds_lit)
	sky_material.set_shader_parameter(&"clouds_shade_color", p.clouds_shade)
	environment.ambient_light_energy = p.ambient_energy
	environment.fog_light_color = p.fog_color
	environment.fog_density = p.fog_density
	environment.fog_height = p.fog_height
	environment.fog_height_density = p.fog_height_density
	sun.light_color = p.sun_color
	sun.light_energy = p.sun_energy
	sun.rotation_degrees = Vector3(-p.sun_elevation_deg, p.sun_azimuth_deg, 0.0)
	globals = {&"look_surface_0": p.surface_0, &"look_surface_1": p.surface_1,
		&"look_surface_2": p.surface_2, &"look_surface_3": p.surface_3, &"look_accent": p.accent,
		&"look_ground_detail": p.ground_detail}
	for key: StringName in globals:
		RenderingServer.global_shader_parameter_set(key, globals[key])
	ParticlePresets.dust_tint = p.dust_tint
	_apply_quality()


## T-040: cloud drift goes through a global uniform, not the sky shader's TIME (which would make
## Godot re-render the radiance cubemap every frame). Wrapped to 0..1: the texture tiles.
func _process(delta: float) -> void:
	if palette == null or palette.clouds == null:
		return
	cloud_offset = (cloud_offset + palette.clouds_drift * delta).posmod(1.0)
	RenderingServer.global_shader_parameter_set(&"look_cloud_offset", cloud_offset)


static func _mobile() -> bool:
	return OS.has_feature("mobile") or OS.get_environment("CARWARS_MOBILE_SHADOWS") == "1"


func _exit_tree() -> void:
	if Tuning.tuning_changed.is_connected(_on_tuning_changed):
		Tuning.tuning_changed.disconnect(_on_tuning_changed)


func _apply_quality() -> void:
	if sun == null or environment == null:
		return
	sun.shadow_enabled = Tuning.get_bool("vfx.sun_shadows")
	environment.glow_enabled = Tuning.get_bool("vfx.glow")


func _on_tuning_changed(key: String, _value: Variant) -> void:
	if key == "vfx.sun_shadows" or key == "vfx.glow":
		_apply_quality()
