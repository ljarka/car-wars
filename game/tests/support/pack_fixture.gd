## Vehicle-pack fixtures for tests and captures (T-027a): writes pack folders under
## `user://test_vehicle_packs/` from a source `.glb` (or a generated wheel-less box model).
## Public (static): `ROOT`, `KENNEY_GLB`, `base_physics(base)`, `manifest(id, base, physics)`,
## `install(id, base, glb_src, physics, extra) -> String` (pack dir), `write_box_glb(path, size)`,
## `cleanup()` (unloads every fixture pack and deletes the folder).
class_name PackFixture
extends RefCounted

const ROOT: String = "user://test_vehicle_packs"
## An older Kenney-style car: `body` + `wheel-*`, embedded texture, no mounts / MG / damage morphs.
const KENNEY_GLB: String = "res://assets/generated/cars/viper.glb"


## The base car's current values for every pack physics field.
static func base_physics(base: String) -> Dictionary:
	var out: Dictionary = {}
	for field: String in Tuning.config.packs.fields():
		out[field] = Tuning.config.default_value("vehicles.%s.%s" % [base, field])
	return out


static func manifest(id: String, base: String, physics: Dictionary) -> Dictionary:
	return {"format": 1, "id": id, "name": id.capitalize(), "version": 1, "base": base,
		"chassis": "car", "special": VehicleRegistry.special_id(base),
		"charges": VehicleRegistry.special_charges(base), "model": "model.glb",
		"model_forward": "+z", "physics": physics}


## Writes `ROOT/<id>/` (manifest + model) and returns its path; `extra` overrides manifest fields.
static func install(id: String, base: String, glb_src: String, physics: Dictionary,
		extra: Dictionary = {}) -> String:
	var dir: String = ROOT.path_join(id)
	DirAccess.make_dir_recursive_absolute(dir)
	var data: Dictionary = manifest(id, base, physics)
	data.merge(extra, true)
	var f: FileAccess = FileAccess.open(dir.path_join("manifest.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	if glb_src.begins_with("box:"):
		write_box_glb(dir.path_join("model.glb"), Vector3(1.8, 1.2, 4.2))
	elif not glb_src.is_empty():
		var out: FileAccess = FileAccess.open(dir.path_join("model.glb"), FileAccess.WRITE)
		out.store_buffer(FileAccess.get_file_as_bytes(glb_src))
		out.close()
	return dir


## A wheel-less box car exported with `GLTFDocument` (no `body`, no wheels, no MG).
static func write_box_glb(path: String, size: Vector3) -> void:
	var root: Node3D = Node3D.new()
	root.name = "BoxCar"
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "hull"
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.position = Vector3(0.0, size.y * 0.5, 0.0)
	root.add_child(mi)
	mi.owner = root
	var doc: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	doc.append_from_scene(root, state)
	doc.write_to_filesystem(state, path)
	root.free()


static func cleanup() -> void:
	for vid: String in VehicleRegistry.pack_ids():
		PackLoader.unload(vid)
	_remove_tree(ROOT)


static func _remove_tree(path: String) -> void:
	var dir: DirAccess = DirAccess.open(path)
	if dir == null:
		return
	for sub: String in dir.get_directories():
		_remove_tree(path.path_join(sub))
	for file: String in dir.get_files():
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)
