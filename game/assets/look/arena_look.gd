## Applies the shared look to an arena (ADR 0016 item 1): duplicates `world_environment_base.tres`,
## recolours sky / fog / ambient from a `LookPalette`, sets the `look_*` global shader uniforms
## read by `world_surface.gdshader`, and creates the one shadowed sun. `vfx.low_quality` turns
## sun shadows and glow off (Low preset). Arena scenes contain one `ArenaLook` node.
## Public: `base_environment`, `palette`, `apply(palette)`, `environment`, `sun`, `globals` (the
## global shader values last set).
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

var environment: Environment
var globals: Dictionary = {}
var sun: DirectionalLight3D
var _world: WorldEnvironment


func _ready() -> void:
	environment = base_environment.duplicate(true) as Environment
	_world = WorldEnvironment.new()
	_world.environment = environment
	add_child(_world)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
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
	var sky: ProceduralSkyMaterial = environment.sky.sky_material as ProceduralSkyMaterial
	sky.sky_top_color = p.sky_top
	sky.sky_horizon_color = p.sky_horizon
	sky.ground_horizon_color = p.ground_horizon
	sky.ground_bottom_color = p.ground_bottom
	environment.ambient_light_energy = p.ambient_energy
	environment.fog_light_color = p.fog_color
	environment.fog_density = p.fog_density
	environment.fog_height = p.fog_height
	environment.fog_height_density = p.fog_height_density
	sun.light_color = p.sun_color
	sun.light_energy = p.sun_energy
	sun.rotation_degrees = Vector3(-p.sun_elevation_deg, p.sun_azimuth_deg, 0.0)
	globals = {&"look_surface_0": p.surface_0, &"look_surface_1": p.surface_1,
		&"look_surface_2": p.surface_2, &"look_surface_3": p.surface_3, &"look_accent": p.accent}
	for key: StringName in globals:
		RenderingServer.global_shader_parameter_set(key, globals[key])
	_apply_quality()


func _apply_quality() -> void:
	var low: bool = Tuning.get_bool("vfx.low_quality")
	sun.shadow_enabled = not low
	environment.glow_enabled = not low


func _on_tuning_changed(key: String, _value: Variant) -> void:
	if key == "vfx.low_quality":
		_apply_quality()
