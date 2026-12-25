## One shadow draw call per mesh (T-061). Godot draws the sun shadow of a mesh surface by surface
## (14-22 materials per car), although every opaque surface leaves the same kind of shadow. This
## gives a multi-material mesh a child that only casts the shadow: its opaque surfaces joined (one
## surface per cull mode), cut-out ones (liveries, tinted glass) copied with their material, with the
## same vertices, LOD steps and blend shapes, and switches the original's own shadow off. Same silhouette, nothing visible changes. The joined mesh is cached on
## the source mesh, so cars and crates of one kind share it.
## Call `apply` after material overrides are set. Public (static): `apply(root)`,
## `sync_blend_shapes(mi)` after changing blend shape weights, `NODE_NAME`.
class_name ShadowMerge
extends RefCounted

const NODE_NAME: String = "MergedShadow"
const _META: StringName = &"merged_shadow_mesh"
const _MAX_16_BIT_VERTICES: int = 65536


static func apply(root: Node) -> void:
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		_apply_one(node as MeshInstance3D)
	if root is MeshInstance3D:
		_apply_one(root as MeshInstance3D)


static func sync_blend_shapes(mi: MeshInstance3D) -> void:
	var shadow: MeshInstance3D = mi.get_node_or_null(NODE_NAME) as MeshInstance3D
	if shadow == null:
		return
	for i: int in shadow.get_blend_shape_count():
		shadow.set_blend_shape_value(i, mi.get_blend_shape_value(i))


static func _apply_one(mi: MeshInstance3D) -> void:
	if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON or mi.has_node(NODE_NAME):
		return
	var mesh: ArrayMesh = mi.mesh as ArrayMesh
	if mesh == null or mi.skin != null:
		return
	var groups: Dictionary = {}  # cull mode -> plain opaque surfaces
	var special: Array[int] = []  # alpha scissor / depth pre-pass: the shadow needs their material
	if not _sort_surfaces(mi, mesh, groups, special):
		return
	var plain: int = 0
	for surfaces: Array in groups.values():
		plain += surfaces.size()
	if plain <= groups.size():
		return  # nothing to join
	var joined: ArrayMesh = _joined(mesh, groups, special)
	if joined == null:
		return
	var shadow := MeshInstance3D.new()
	shadow.name = NODE_NAME
	shadow.mesh = joined
	for k: int in special.size():
		shadow.set_surface_override_material(groups.size() + k, mi.get_active_material(special[k]))
	shadow.layers = mi.layers
	shadow.lod_bias = mi.lod_bias
	shadow.custom_aabb = mi.get_aabb()  # same LOD choice as the source, also without its glass
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	mi.add_child(shadow)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sync_blend_shapes(mi)


## Sorts the shadow-casting surfaces; false = a surface this class does not understand, leave the
## mesh alone.
static func _sort_surfaces(mi: MeshInstance3D, mesh: ArrayMesh, groups: Dictionary, special: Array[int]) -> bool:
	for i: int in mesh.get_surface_count():
		var mat: BaseMaterial3D = mi.get_active_material(i) as BaseMaterial3D
		if mat == null or mesh.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES or mat.grow \
				or mat.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED \
				or mat.blend_mode != BaseMaterial3D.BLEND_MODE_MIX:
			return false
		if mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
			continue  # blended surfaces cast no shadow in Godot either
		if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			special.append(i)
			continue
		if not groups.has(mat.cull_mode):
			groups[mat.cull_mode] = []
		(groups[mat.cull_mode] as Array).append(i)
	return true


static func _joined(mesh: ArrayMesh, groups: Dictionary, special: Array[int]) -> ArrayMesh:
	var key: String = str([groups, special])
	var cache: Dictionary = mesh.get_meta(_META, {})
	if cache.has(key):
		return cache[key]
	var blends: int = mesh.get_blend_shape_count()
	# The importer's shadow mesh has the same triangles with fewer vertices (never with blend shapes).
	var source: ArrayMesh = mesh.shadow_mesh if mesh.shadow_mesh != null and blends == 0 else mesh
	var out := ArrayMesh.new()
	out.blend_shape_mode = mesh.blend_shape_mode
	for b: int in blends:
		out.add_blend_shape(mesh.get_blend_shape_name(b))
	for cull: int in groups:
		if not _add_joined_surface(out, source, groups[cull] as Array, blends):
			return null
		var mat := StandardMaterial3D.new()
		mat.cull_mode = cull as BaseMaterial3D.CullMode
		out.surface_set_material(out.get_surface_count() - 1, mat)
	for i: int in special:
		var lods: Dictionary = _lods(mesh, i, mesh.surface_get_arrays(i), 0)
		lods.erase(0.0)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(i),
				mesh.surface_get_blend_shape_arrays(i), lods)
	cache[key] = out
	mesh.set_meta(_META, cache)
	return out


static func _add_joined_surface(out: ArrayMesh, source: ArrayMesh, surfaces: Array, blends: int) -> bool:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var shape_vertices: Array[PackedVector3Array] = []
	var shape_normals: Array[PackedVector3Array] = []
	for b: int in blends:
		shape_vertices.append(PackedVector3Array())
		shape_normals.append(PackedVector3Array())
	var steps: Array[Dictionary] = []  # per surface: LOD edge length (0 = full detail) -> indices
	var edges: Dictionary = {}
	for i: int in surfaces:
		var arrays: Array = source.surface_get_arrays(i)
		if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX] == null:
			return false
		var lods: Dictionary = _lods(source, i, arrays, vertices.size())
		steps.append(lods)
		edges.merge(lods)
		vertices.append_array(arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		if blends == 0:
			continue
		normals.append_array(arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)
		var shapes: Array[Array] = source.surface_get_blend_shape_arrays(i)
		for b: int in blends:
			shape_vertices[b].append_array(shapes[b][Mesh.ARRAY_VERTEX] as PackedVector3Array)
			shape_normals[b].append_array(shapes[b][Mesh.ARRAY_NORMAL] as PackedVector3Array)
	var joined: Array = []
	joined.resize(Mesh.ARRAY_MAX)
	joined[Mesh.ARRAY_VERTEX] = vertices
	joined[Mesh.ARRAY_INDEX] = _indices_at(steps, 0.0)
	var blend_arrays: Array[Array] = []
	if blends > 0:
		joined[Mesh.ARRAY_NORMAL] = normals
		for b: int in blends:
			var shape: Array = []
			shape.resize(Mesh.ARRAY_CUSTOM0)
			shape[Mesh.ARRAY_VERTEX] = shape_vertices[b]
			shape[Mesh.ARRAY_NORMAL] = shape_normals[b]
			blend_arrays.append(shape)
	var joined_lods: Dictionary = {}
	for edge: float in edges:
		if edge > 0.0:
			joined_lods[edge] = _indices_at(steps, edge)
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, joined, blend_arrays, joined_lods)
	return true


## Every surface at the LOD step it would use itself when the renderer reaches `edge`.
static func _indices_at(steps: Array[Dictionary], edge: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	for lods: Dictionary in steps:
		var best: float = 0.0
		for e: float in lods:
			if e <= edge:
				best = maxf(best, e)
		out.append_array(lods[best] as PackedInt32Array)
	return out


static func _lods(source: ArrayMesh, surface: int, arrays: Array, offset: int) -> Dictionary:
	var count: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var full := PackedInt32Array()
	if arrays[Mesh.ARRAY_INDEX] != null:
		full = arrays[Mesh.ARRAY_INDEX]
	else:
		full.resize(count)
		for k: int in count:
			full[k] = k
	var out: Dictionary = {0.0: _shifted(full, offset)}
	var data: Dictionary = RenderingServer.mesh_get_surface(source.get_rid(), surface)
	var width: int = 2 if count <= _MAX_16_BIT_VERTICES else 4
	for lod: Dictionary in data.get("lods", []):
		var bytes: PackedByteArray = lod["index_data"]
		var idx := PackedInt32Array()
		if width == 4:
			idx = bytes.to_int32_array()
		else:
			idx.resize(bytes.size() / width)
			for k: int in idx.size():
				idx[k] = bytes.decode_u16(k * width)
		out[float(lod["edge_length"])] = _shifted(idx, offset)
	return out


static func _shifted(indices: PackedInt32Array, offset: int) -> PackedInt32Array:
	if offset == 0:
		return indices
	var out: PackedInt32Array = indices.duplicate()
	for k: int in out.size():
		out[k] += offset
	return out
