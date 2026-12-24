## Builds `ParticleProcessMaterial`s from plain specs (T-007c). Process materials are created in
## code on purpose: on Godot 4.6.3 a `ParticleProcessMaterial` stored as a `.tscn` sub-resource is
## reported as a leaked particle shader at exit (`ParticlesShaderRD were never freed`), the same
## material built at runtime is not. Draw-pass materials (flipbook textures) stay in the scenes.
## Spec: any `ParticleProcessMaterial` property name -> value, plus `ramp` (alpha/colour over
## life) as `[[offset, Color], ...]`. Public (static): `build(spec) -> ParticleProcessMaterial`,
## `apply(material, spec)`, `dust_tint` (tyre dust colour of the current arena, set by `ArenaLook`).
class_name ParticlePresets
extends RefCounted

const RAMP_KEY: String = "ramp"

static var dust_tint: Color = Color(0.82, 0.58, 0.4)


static func build(spec: Dictionary) -> ParticleProcessMaterial:
	var m: ParticleProcessMaterial = ParticleProcessMaterial.new()
	apply(m, spec)
	return m


## Re-tunes an existing material in place (uniforms only — same shader variant as long as both
## specs set the same keys): switching to a new material mid-game leaks a particle shader (4.6.3).
static func apply(m: ParticleProcessMaterial, spec: Dictionary) -> void:
	for key: String in spec:
		if key == RAMP_KEY:
			m.color_ramp = _ramp(spec[key])
		else:
			m.set(key, spec[key])


static func _ramp(points: Array) -> GradientTexture1D:
	var g: Gradient = Gradient.new()
	var offsets: PackedFloat32Array = PackedFloat32Array()
	var colors: PackedColorArray = PackedColorArray()
	for p: Variant in points:
		var pair: Array = p
		offsets.append(float(pair[0]))
		colors.append(pair[1] as Color)
	g.offsets = offsets
	g.colors = colors
	var tex: GradientTexture1D = GradientTexture1D.new()
	tex.gradient = g
	return tex
