## Particle and overlay builders for `DamageVfx` (T-012): keeps `damage_vfx.gd` well below the
## 300-line cap while keeping its public `build_emitters` / `build_sparks` helpers intact.
## Public (static): `damage_overlay(tint, rough, uv_scale)`, `build_emitters(parent)`,
## `build_sparks(parent)`, `emitter(parent, name, tex, quad_m, amount, lifetime, spec, additive)`.
class_name DamageVfxBuilders
extends RefCounted

const SMOKE_TEX: String = "res://assets/generated/textures/smoke_flipbook.png"
const FIRE_TEX: String = "res://assets/generated/textures/fire_flipbook.png"
const SPARK_TEX: String = "res://assets/generated/textures/flash.png"
const SCORCH_TEX: String = "res://assets/generated/textures/scorch.png"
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


## Hits on a car (T-067): bigger and faster than the jaw sparks, readable from 10-20 m on a phone.
const HIT_SPARKS: Dictionary = {
	"emission_shape": ParticleProcessMaterial.EMISSION_SHAPE_SPHERE, "emission_sphere_radius": 0.12,
	"direction": Vector3(0, 1, 0), "spread": 85.0, "initial_velocity_min": 5.0,
	"initial_velocity_max": 12.0, "gravity": Vector3(0, -14, 0), "scale_min": 0.5, "scale_max": 1.6,
}


static func damage_overlay(tint: Color, rough: float, uv_scale: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = tint
	m.albedo_texture = load(SCORCH_TEX) as Texture2D
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * uv_scale
	m.roughness = rough
	m.metallic = 0.0
	return m


static func build_emitters(parent: Node) -> Array[GPUParticles3D]:
	return [
		_emitter(parent, "GreySmoke", SMOKE_TEX, 1.6, 14, 2.0, GREY_SMOKE, false),
		_emitter(parent, "BlackSmoke", SMOKE_TEX, 1.8, 16, 2.2, BLACK_SMOKE, false),
		_emitter(parent, "Flames", FIRE_TEX, 1.1, 14, 0.7, FLAMES, true),
		_emitter(parent, "Sparks", "", 0.36, 16, 0.4, HIT_SPARKS, true),
	]


static func build_sparks(parent: Node) -> GPUParticles3D:
	return _emitter(parent, "Sparks", "", 0.08, 16, 0.5, SPARKS, true)


## A smoke / fire emitter with a custom size (gas station, T-048); `spec` as the presets above.
static func emitter(parent: Node, node_name: String, tex_path: String, quad_m: float, amount: int,
		lifetime: float, spec: Dictionary, additive: bool) -> GPUParticles3D:
	return _emitter(parent, node_name, tex_path, quad_m, amount, lifetime, spec, additive)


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
