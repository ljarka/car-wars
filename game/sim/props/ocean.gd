## Sea around Paradise Island (T-060): a `WaterZone` (cars wade slowly, spray, splash sound) that
## reaches from the sea bed up to the water surface, plus the animated surface mesh. The surface is
## one polar grid: dense near the island, stretching to the horizon. The node's own height is the
## sea level; dry ground is above it, so the zone needs no shoreline of its own. Water depth in the
## shader comes from the arena's height map. Static geometry on both peers: nothing is replicated.
## Prefab `arenas/prefabs/ocean.tscn`. Public: `height_map`, plus `WaterZone`'s `cars_inside()`.
class_name Ocean
extends WaterZone

const MATERIAL: String = "res://assets/look/ocean.tres"
const ZONE_HALF_M: float = 100.0
const ZONE_DEPTH_M: float = 6.0
const SEGMENTS: int = 120
const NEAR_STEP_M: float = 3.0
const NEAR_END_M: float = 105.0
const FAR_GROWTH: float = 1.3
const FAR_END_M: float = 200000.0      # the horizon, also from a high camera

@export_file("*.exr") var height_map: String = ""


func _ready() -> void:
	super._ready()
	var shape := BoxShape3D.new()
	shape.size = Vector3(ZONE_HALF_M * 2.0, ZONE_DEPTH_M, ZONE_HALF_M * 2.0)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = -ZONE_DEPTH_M * 0.5
	add_child(col)
	var mat: ShaderMaterial = (load(MATERIAL) as ShaderMaterial).duplicate() as ShaderMaterial
	var heights: Image = HeightmapGround.load_heights(height_map)
	mat.set_shader_parameter(&"height_map", HeightmapGround.texture(height_map))
	mat.set_shader_parameter(&"map_half_m", HeightmapGround.half_size_m(heights))
	var mi := MeshInstance3D.new()
	mi.name = "Surface"
	mi.mesh = _polar_grid()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _polar_grid() -> ArrayMesh:
	var radii := PackedFloat32Array()
	var r: float = NEAR_STEP_M
	while r < FAR_END_M:
		radii.append(r)
		r = r + NEAR_STEP_M if r < NEAR_END_M else r * FAR_GROWTH
	radii.append(FAR_END_M)
	var verts := PackedVector3Array([Vector3.ZERO])
	var idx := PackedInt32Array()
	for ring: int in radii.size():
		for s: int in SEGMENTS:
			var a: float = TAU * float(s) / float(SEGMENTS)
			verts.append(Vector3(cos(a) * radii[ring], 0.0, sin(a) * radii[ring]))
			var n: int = (s + 1) % SEGMENTS
			if ring == 0:
				idx.append_array([0, 1 + s, 1 + n])
				continue
			var inner: int = 1 + (ring - 1) * SEGMENTS
			var outer: int = inner + SEGMENTS
			idx.append_array([inner + s, outer + s, outer + n, inner + s, outer + n, inner + n])
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	normals.fill(Vector3.UP)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
