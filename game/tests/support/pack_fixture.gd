## Vehicle-pack fixtures for tests and captures (T-027a): writes pack folders under
## `user://test_vehicle_packs/` from a source `.glb` (or a generated wheel-less box model).
## Public (static): `ROOT`, `KENNEY_GLB`, `base_physics(base)`, `manifest(id, base, physics)`,
## `install(id, base, glb_src, physics, extra) -> String` (pack dir; `BOX_MODELS` keys = generated
## box models), `write_box_glb(path, size, body_materials)`,
## `write_zip(path, files)`, `pack_zip(id, base, glb_src, version, extra)`, `catalog_entry(...)`,
## `cleanup()` (unloads every fixture pack, deletes its folder, staging and downloads).
class_name PackFixture
extends RefCounted

const ROOT: String = "user://test_vehicle_packs"
const SERVER_CFG: String = "user://test_vehicle_library.cfg"
## An older Kenney-style car: `body` + `wheel-*`, embedded texture, no mounts / MG / damage morphs.
const KENNEY_GLB: String = "res://assets/generated/cars/viper.glb"
## Generated box models for `install`: source -> `body` materials (none = a plain `hull`).
const BOX_MODELS: Dictionary = {"box:": [], "lamp:": ["reverse_light"],
	"signals:": ["turn_signal_left", "turn_signal_right"]}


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
	if BOX_MODELS.has(glb_src):
		write_box_glb(dir.path_join("model.glb"), Vector3(1.8, 1.2, 4.2), BOX_MODELS[glb_src])
	elif not glb_src.is_empty():
		var out: FileAccess = FileAccess.open(dir.path_join("model.glb"), FileAccess.WRITE)
		out.store_buffer(FileAccess.get_file_as_bytes(glb_src))
		out.close()
	return dir


## A wheel-less box car exported with `GLTFDocument` (no `body`, no wheels, no MG). With
## `body_materials` the box is named `body`, one surface per material name (T-030 / T-031).
static func write_box_glb(path: String, size: Vector3, body_materials: Array = []) -> void:
	var root: Node3D = Node3D.new()
	root.name = "BoxCar"
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "hull" if body_materials.is_empty() else "body"
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	mi.mesh = box
	if not body_materials.is_empty():
		var mesh: ArrayMesh = ArrayMesh.new()
		for i: int in body_materials.size():
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, box.get_mesh_arrays())
			var mat: StandardMaterial3D = StandardMaterial3D.new()
			mat.resource_name = str(body_materials[i])
			mesh.surface_set_material(i, mat)
		mi.mesh = mesh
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
	PackInstaller.remove_tree(ROOT)
	PackInstaller.remove_tree(PackInstaller.STAGING_DIR)
	PackInstaller.remove_tree(VehicleLibrary.DOWNLOAD_DIR)
	LibraryServer.path = SERVER_CFG  # never read / write the developer's real server settings
	LibraryServer.clear()


## Writes a zip of `files` (entry name -> bytes) to `path`.
static func write_zip(path: String, files: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var zip: ZIPPacker = ZIPPacker.new()
	zip.open(path)
	for entry: String in files.keys():
		zip.start_file(entry)
		zip.write_file(files[entry])
		zip.close_file()
	zip.close()


## A pack archive for `id` (installs the pack folder in a scratch dir to reuse `install`, then
## zips it); `extra` adds or replaces zip entries. Returns the zip path.
static func pack_zip(id: String, base: String, glb_src: String, version: int = 1,
		extra: Dictionary = {}) -> String:
	var src: String = install(id, base, glb_src, base_physics(base), {"version": version})
	var files: Dictionary = {"manifest.json": FileAccess.get_file_as_bytes(src.path_join("manifest.json")),
		"model.glb": FileAccess.get_file_as_bytes(src.path_join("model.glb"))}
	files.merge(extra, true)
	PackInstaller.remove_tree(src)
	var path: String = ROOT.path_join("zips").path_join("%s_v%d.zip" % [id, version])
	write_zip(path, files)
	return path


## A catalog entry for a pack zip (sha256 + size from the file).
static func catalog_entry(id: String, zip_path: String, version: int = 1, base: String = "bruiser") -> Dictionary:
	return {"id": id, "name": id.capitalize(), "version": version, "format": 1, "base": base,
		"chassis": "car", "special": VehicleRegistry.special_id(base),
		"size_bytes": FileAccess.get_file_as_bytes(zip_path).size(),
		"sha256": PackInstaller.file_sha256(zip_path), "url": zip_path.get_file(),
		"thumb_url": "", "physics": base_physics(base)}
