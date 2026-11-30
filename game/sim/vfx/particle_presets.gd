## Builds `ParticleProcessMaterial`s from plain specs (T-007c). Process materials are created in
## code on purpose: on Godot 4.6.3 a `ParticleProcessMaterial` stored as a `.tscn` sub-resource is
## reported as a leaked particle shader at exit (`ParticlesShaderRD were never freed`), the same
## material built at runtime is not. Draw-pass materials (flipbook textures) stay in the scenes.
## Spec: any `ParticleProcessMaterial` property name -> value, plus `ramp` (alpha/colour over
## life) as `[[offset, Color], ...]`. Public (static): `build(spec) -> ParticleProcessMaterial`.
class_name ParticlePresets
extends RefCounted

const RAMP_KEY: String = "ramp"


static func build(spec: Dictionary) -> ParticleProcessMaterial:
	var m: ParticleProcessMaterial = ParticleProcessMaterial.new()
	for key: String in spec:
		if key == RAMP_KEY:
			m.color_ramp = _ramp(spec[key])
		else:
			m.set(key, spec[key])
	return m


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
