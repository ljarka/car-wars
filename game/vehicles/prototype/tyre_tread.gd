## Lugged tyre tread (Crusher, Viper): the roster generator gives those tyres a round carcass with
## material `tyre_lug` and lathe UVs (U around the tyre, V across its profile, tread band ~0.22..0.78).
## `apply(model)` lays one shared procedural tread on them: staggered block rows split by a centre
## groove and slanted lateral grooves, as a normal map + darkened grooves (no extra geometry).
## Public: `TyreTread.apply(model: Node3D)`.
class_name TyreTread
extends RefCounted

const MATERIAL_NAME: String = "tyre_lug"
## Tread pitches around the tyre (one texture tile each).
const PITCHES: float = 18.0
const TEX_U: int = 64
const TEX_V: int = 256
## Tread band edges and centre groove half width (V), lateral groove width (U, share of a pitch).
const BAND_MIN: float = 0.2
const BAND_MAX: float = 0.8
const CENTRE_GROOVE: float = 0.025
const LATERAL_GROOVE: float = 0.16
## Lateral grooves lean this much U per V (directional pattern).
const SLANT: float = 0.35
const GROOVE_SHADE: float = 0.4
const NORMAL_STRENGTH: float = 2.2

static var _material: StandardMaterial3D = null


static func apply(model: Node3D) -> void:
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh == null:
			continue
		for i: int in mi.mesh.get_surface_count():
			var source: BaseMaterial3D = mi.mesh.surface_get_material(i) as BaseMaterial3D
			if source != null and source.resource_name == MATERIAL_NAME:
				mi.set_surface_override_material(i, _shared(source))


static func _shared(source: BaseMaterial3D) -> StandardMaterial3D:
	if _material == null:
		_material = source.duplicate() as StandardMaterial3D
		var heights: PackedFloat32Array = _heights()
		_material.albedo_texture = _albedo(heights)
		_material.normal_enabled = true
		_material.normal_texture = _normals(heights)
		_material.normal_scale = 1.0
		_material.uv1_scale = Vector3(PITCHES, 1.0, 1.0)
	return _material


## 1 = tread block / sidewall surface, 0 = groove floor (soft 1-2 px edges).
static func _heights() -> PackedFloat32Array:
	var h: PackedFloat32Array = PackedFloat32Array()
	h.resize(TEX_U * TEX_V)
	for y: int in TEX_V:
		var v: float = (float(y) + 0.5) / float(TEX_V)
		for x: int in TEX_U:
			var u: float = (float(x) + 0.5) / float(TEX_U)
			h[y * TEX_U + x] = _height(u, v)
	return h


static func _height(u: float, v: float) -> float:
	if v < BAND_MIN or v > BAND_MAX:
		return 1.0
	var px_v: float = 1.0 / float(TEX_V)
	var px_u: float = 1.0 / float(TEX_U)
	var centre: float = smoothstep(CENTRE_GROOVE, CENTRE_GROOVE + 2.0 * px_v, absf(v - 0.5))
	# Each half row has its own lateral groove, the right half offset half a pitch (staggered).
	var row_offset: float = 0.0 if v < 0.5 else 0.5
	var along: float = fposmod(u - row_offset - (v - 0.5) * SLANT * signf(v - 0.5), 1.0)
	var dist: float = minf(along, 1.0 - along)
	var lateral: float = smoothstep(LATERAL_GROOVE * 0.5, LATERAL_GROOVE * 0.5 + 2.0 * px_u, dist)
	return minf(centre, lateral)


static func _albedo(h: PackedFloat32Array) -> ImageTexture:
	var img: Image = Image.create(TEX_U, TEX_V, true, Image.FORMAT_RGBA8)
	for y: int in TEX_V:
		for x: int in TEX_U:
			var shade: float = lerpf(GROOVE_SHADE, 1.0, h[y * TEX_U + x])
			img.set_pixel(x, y, Color(shade, shade, shade, 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _normals(h: PackedFloat32Array) -> ImageTexture:
	var img: Image = Image.create(TEX_U, TEX_V, true, Image.FORMAT_RGBA8)
	for y: int in TEX_V:
		for x: int in TEX_U:
			var du: float = h[y * TEX_U + (x + 1) % TEX_U] - h[y * TEX_U + (x - 1 + TEX_U) % TEX_U]
			var dv: float = h[mini(y + 1, TEX_V - 1) * TEX_U + x] - h[maxi(y - 1, 0) * TEX_U + x]
			var n: Vector3 = Vector3(-du * NORMAL_STRENGTH, dv * NORMAL_STRENGTH, 1.0).normalized()
			img.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5, 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
