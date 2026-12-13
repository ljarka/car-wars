## Batches repeated static arena scenery into `MultiMeshInstance3D` nodes (one per mesh surface per
## `(scene, cast_shadow)` group) so dense foliage and ground details cost a handful of draw calls
## instead of hundreds. Animated or special scenes fall back to regular instantiation.
## Public (static): `place_batched(holder, items, anim, is_light_fn, is_detail_fn, disable_shadows_fn)`.
class_name SceneryBatcher
extends RefCounted

const DETAIL_VISIBILITY_END_M: float = 95.0


static func place_batched(
	holder: Node3D,
	items: Array,
	anim: SceneryAnimator,
	is_light_fn: Callable,
	is_detail_fn: Callable,
	disable_shadows_fn: Callable,
) -> void:
	var groups: Dictionary = {}
	var order: Array[String] = []
	for it: Variant in items:
		var d: Dictionary = it
		var path: String = str(d["scene"])
		var pos: Vector3 = LayoutSchema.vec3(d["pos"])
		var yaw_deg: float = float(d.get("yaw_deg", 0.0))
		var sc_raw: Variant = d.get("scale", 1.0)
		var sc: Vector3 = LayoutSchema.vec3(sc_raw) if sc_raw is Array else Vector3.ONE * float(sc_raw)
		var default_shadow: bool = Vector2(pos.x, pos.z).length() <= 85.0 and not bool(is_light_fn.call(path))
		var cast_shadow: bool = bool(d.get("cast_shadow", default_shadow))
		var vis_end: float = float(d.get("visibility_end_m", DETAIL_VISIBILITY_END_M if bool(is_detail_fn.call(path)) else 0.0))
		var key: String = "%s|%d|%.1f" % [path, 1 if cast_shadow else 0, vis_end]
		if not groups.has(key):
			groups[key] = {"path": path, "cast_shadow": cast_shadow, "vis_end": vis_end, "entries": []}
			order.append(key)
		(groups[key]["entries"] as Array).append({"pos": pos, "yaw_deg": yaw_deg, "scale": sc})

	for key: String in order:
		var g: Dictionary = groups[key]
		var path: String = str(g["path"])
		var cast_shadow: bool = bool(g["cast_shadow"])
		var vis_end: float = float(g["vis_end"])
		var entries: Array = g["entries"]
		var packed: PackedScene = load(path) as PackedScene if path.begins_with("res://") else null
		if packed == null and path.begins_with("res://"):
			continue
		if entries.size() < 2 or _is_animated_path(path):
			_place_individual(holder, packed, path, entries, cast_shadow, vis_end, anim, disable_shadows_fn)
			continue
		var template: Node3D = packed.instantiate() as Node3D if packed != null else PackLoader.load_model(path)
		if template == null or not _can_batch(template):
			if template != null:
				template.free()
			_place_individual(holder, packed, path, entries, cast_shadow, vis_end, anim, disable_shadows_fn)
			continue
		var parts: Array[Dictionary] = []
		_collect_meshes(template, Transform3D.IDENTITY, parts)
		template.free()
		if parts.is_empty():
			continue
		var xforms: Array[Transform3D] = []
		xforms.resize(entries.size())
		for i: int in entries.size():
			var e: Dictionary = entries[i]
			var basis := Basis(Vector3.UP, deg_to_rad(float(e["yaw_deg"]))).scaled_local(e["scale"] as Vector3)
			xforms[i] = Transform3D(basis, e["pos"] as Vector3)
		_emit_multimeshes(holder, path, parts, xforms, cast_shadow, vis_end)


static func _is_animated_path(path: String) -> bool:
	return path.ends_with("radarEquipment.glb") or path.ends_with("windmill.glb")


static func _can_batch(node: Node) -> bool:
	if node.name == "rotor" or node is Light3D or node is CollisionObject3D or node is AnimationPlayer:
		return false
	for child: Node in node.get_children():
		if not _can_batch(child):
			return false
	return true


static func _collect_meshes(node: Node, parent_xf: Transform3D, out: Array[Dictionary]) -> void:
	var xf: Transform3D = parent_xf
	if node is Node3D:
		xf = parent_xf * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			out.append({"mesh": mi.mesh, "xf": xf, "mat": mi.material_override})
	for child: Node in node.get_children():
		_collect_meshes(child, xf, out)


static func _emit_multimeshes(
	holder: Node3D,
	path: String,
	parts: Array[Dictionary],
	xforms: Array[Transform3D],
	cast_shadow: bool,
	vis_end: float,
) -> void:
	var stem: String = path.get_file().get_basename()
	var part_idx: int = 0
	for p: Dictionary in parts:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = p["mesh"] as Mesh
		mm.instance_count = xforms.size()
		var local_xf: Transform3D = p["xf"] as Transform3D
		for i: int in xforms.size():
			mm.set_instance_transform(i, xforms[i] * local_xf)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Batch_%s_%d" % [stem, part_idx]
		mmi.multimesh = mm
		if p["mat"] != null:
			mmi.material_override = p["mat"] as Material
		if not cast_shadow:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mmi)
		part_idx += 1


static func _place_individual(
	holder: Node3D,
	packed: PackedScene,
	path: String,
	entries: Array,
	cast_shadow: bool,
	vis_end: float,
	anim: SceneryAnimator,
	disable_shadows_fn: Callable,
) -> void:
	for e_var: Variant in entries:
		var e: Dictionary = e_var
		var node: Node3D = packed.instantiate() as Node3D if packed != null else PackLoader.load_model(path)
		if node == null:
			continue
		node.position = e["pos"] as Vector3
		node.rotation_degrees.y = float(e["yaw_deg"])
		node.scale = e["scale"] as Vector3
		holder.add_child(node)
		if not cast_shadow:
			disable_shadows_fn.call(node)
		if vis_end > 0.0:
			_set_visibility_end(node, vis_end)
		if anim != null:
			anim.register_scenery(node, path)


static func _set_visibility_end(node: Node, vis_end: float) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).visibility_range_end = vis_end
	for child: Node in node.get_children():
		_set_visibility_end(child, vis_end)
