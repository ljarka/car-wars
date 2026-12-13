## Runtime loader for downloaded arena packs (T-056a, mirrors `PackLoader`): scans
## `user://arena_packs/<id>/`, validates `manifest.json`, `layout.json`, and optional `assets/*.glb`
## against `packs.*` caps, and registers valid packs into `ArenaRegistry`.
## Public (static): `PACKS_DIR`, `scan(root := PACKS_DIR) -> Dictionary`,
## `validate_dir(dir_path) -> Dictionary`, `load_pack(dir_path) -> PackedStringArray`,
## `unload(arena_id)`.
class_name ArenaPackLoader
extends RefCounted

const PACKS_DIR: String = "user://arena_packs"


static func scan(root: String = PACKS_DIR) -> Dictionary:
	var out: Dictionary = {}
	if not DirAccess.dir_exists_absolute(root):
		return out
	var dir: DirAccess = DirAccess.open(root)
	if dir == null:
		return out
	dir.list_dir_begin()
	var name: String = dir.get_next()
	while not name.is_empty():
		if dir.current_is_dir() and not name.begins_with("."):
			out[name] = load_pack(root.path_join(name))
		name = dir.get_next()
	dir.list_dir_end()
	return out


static func validate_dir(dir_path: String) -> Dictionary:
	var problems := PackedStringArray()
	var mpath: String = dir_path.path_join("manifest.json")
	if not FileAccess.file_exists(mpath):
		return {"manifest": null, "layout": {}, "problems": PackedStringArray(["manifest.json missing"])}
	var mres: Dictionary = ArenaPackManifest.parse(FileAccess.get_file_as_string(mpath))
	var manifest: ArenaPackManifest = mres["manifest"] as ArenaPackManifest
	problems.append_array(mres["problems"] as PackedStringArray)
	var lpath: String = dir_path.path_join("layout.json")
	var layout: Dictionary = LayoutSchema.load_file(lpath)
	if layout.is_empty():
		problems.append("layout.json missing or invalid JSON")
	else:
		if manifest != null and manifest.missions_only:
			layout["missions_only"] = true
		problems.append_array(LayoutSchema.validate(layout, true, dir_path))
		_validate_pack_glbs(dir_path, layout, problems)
	return {"manifest": manifest, "layout": layout, "problems": problems}


static func load_pack(dir_path: String) -> PackedStringArray:
	var check: Dictionary = validate_dir(dir_path)
	var problems: PackedStringArray = check["problems"] as PackedStringArray
	if not problems.is_empty():
		return problems
	var manifest: ArenaPackManifest = check["manifest"] as ArenaPackManifest
	ArenaRegistry.register_pack(manifest, dir_path)
	return PackedStringArray()


static func unload(arena_id: String) -> void:
	ArenaRegistry.unregister_pack(arena_id)


static func _validate_pack_glbs(dir_path: String, layout: Dictionary, problems: PackedStringArray) -> void:
	var seen: Dictionary = {}
	var max_tris: int = Tuning.get_int("packs.max_triangles")
	for s: Variant in layout.get("scenery", []):
		if not (s is Dictionary):
			continue
		var path: String = str((s as Dictionary).get("scene", ""))
		if not path.begins_with("pack://") or seen.has(path):
			continue
		seen[path] = true
		var rel: String = path.trim_prefix("pack://")
		var full: String = dir_path.path_join(rel)
		var model: Node3D = PackLoader.load_model(full)
		if model == null:
			problems.append("scenery: failed to load %s" % path)
			continue
		var tris: int = PackLoader.triangle_count(model)
		model.free()
		if tris > max_tris:
			problems.append("scenery: %s has %d triangles (max %d)" % [path, tris, max_tris])
