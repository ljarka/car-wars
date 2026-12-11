## Loads installed vehicle packs (ADR 0023, T-027a) from `user://vehicle_packs/<id>/` (the folder
## name must equal the manifest `id`): validates the manifest, enforces the `packs.*` limits (model
## file size, triangles, texture side), loads the `.glb` with `GLTFDocument` (data only, no
## scripts), registers the physics in `Tuning.config.packs` and the car in `VehicleRegistry`.
## A pack with any problem is not registered (and a previous version of it is removed).
## Public (static): `PACKS_DIR`, `scan(root) -> Dictionary` (folder -> problems, empty = loaded),
## `load_pack(dir) -> PackedStringArray`, `unload(vehicle_id)`, `load_model(path) -> Node3D`
## (null + `last_problems` on failure), `last_problems`.
class_name PackLoader
extends RefCounted

const PACKS_DIR: String = "user://vehicle_packs"
const MANIFEST: String = "manifest.json"
const MB: int = 1024 * 1024
## Binary glTF header: magic `glTF`, version, length (checked before the engine parser runs).
const GLB_MAGIC: String = "glTF"
const GLB_HEADER_BYTES: int = 12

static var last_problems: PackedStringArray = PackedStringArray()


static func scan(root: String = PACKS_DIR) -> Dictionary:
	var out: Dictionary = {}
	var dir: DirAccess = DirAccess.open(root)
	if dir == null:
		return out
	for folder: String in dir.get_directories():
		out[folder] = load_pack(root.path_join(folder))
	return out


static func load_pack(dir: String) -> PackedStringArray:
	var manifest: PackManifest = PackManifest.new()
	var text: String = FileAccess.get_file_as_string(dir.path_join(MANIFEST))
	var problems: PackedStringArray = manifest.parse(text) if not text.is_empty() \
		else PackedStringArray(["manifest: %s missing" % MANIFEST])
	if problems.is_empty() and manifest.id != dir.trim_suffix("/").get_file():
		problems.append("manifest: id '%s' must match the folder name" % manifest.id)
	if not problems.is_empty():
		_drop(manifest, dir)
		return problems
	var physics_problems: PackedStringArray = Tuning.config.packs.register(manifest.vehicle_id(), manifest.physics)
	if not physics_problems.is_empty():
		_drop(manifest, dir)
		return physics_problems
	var model: Node3D = load_model(dir.path_join(manifest.model))
	if model == null:
		_drop(manifest, dir)
		return last_problems
	var packed: PackedScene = PackedScene.new()
	_own(model, model)
	var err: Error = packed.pack(model)
	model.free()
	if err != OK:
		_drop(manifest, dir)
		return PackedStringArray(["model: cannot pack scene (%s)" % error_string(err)])
	VehicleRegistry.register_pack(manifest, packed, dir)
	return PackedStringArray()


static func unload(vehicle_id: String) -> void:
	VehicleRegistry.unregister_pack(vehicle_id)
	Tuning.config.packs.unregister(vehicle_id)


## The glTF scene of `path` within the `packs.*` limits, or null (problems in `last_problems`).
static func load_model(path: String) -> Node3D:
	last_problems = PackedStringArray()
	if not FileAccess.file_exists(path):
		last_problems.append("model: %s missing" % path.get_file())
		return null
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	if bytes.size() > Tuning.get_int("packs.max_glb_mb") * MB:
		last_problems.append("model: file larger than %d MB" % Tuning.get_int("packs.max_glb_mb"))
		return null
	if bytes.size() < GLB_HEADER_BYTES or bytes.slice(0, 4).get_string_from_ascii() != GLB_MAGIC:
		last_problems.append("model: not a binary glTF (.glb) file")
		return null
	var doc: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	if doc.append_from_buffer(bytes, path.get_base_dir(), state) != OK:
		last_problems.append("model: not a valid .glb")
		return null
	var max_px: int = Tuning.get_int("packs.max_texture_px")
	for tex: Texture2D in state.get_images():
		if tex != null and maxi(tex.get_width(), tex.get_height()) > max_px:
			last_problems.append("model: texture larger than %d px" % max_px)
			return null
	var root: Node3D = doc.generate_scene(state) as Node3D
	if root == null:
		last_problems.append("model: no 3D scene in the file")
		return null
	var tris: int = triangle_count(root)
	if tris == 0 or tris > Tuning.get_int("packs.max_triangles"):
		root.free()
		last_problems.append("model: %d triangles (allowed 1-%d)" % [tris, Tuning.get_int("packs.max_triangles")])
		return null
	var mats: int = material_count(root)
	if mats > Tuning.get_int("packs.max_materials"):
		root.free()
		last_problems.append("model: %d materials (allowed %d)" % [mats, Tuning.get_int("packs.max_materials")])
		return null
	return root


static func triangle_count(root: Node) -> int:
	var tris: int = 0
	for found: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (found as MeshInstance3D).mesh
		if not mesh is ArrayMesh:
			continue
		var am: ArrayMesh = mesh as ArrayMesh
		for i: int in am.get_surface_count():
			var idx: int = am.surface_get_array_index_len(i)
			tris += floori((idx if idx > 0 else am.surface_get_array_len(i)) / 3.0)
	return tris


## Distinct surface materials (T-041): each is a draw call plus a shadow draw per car.
static func material_count(root: Node) -> int:
	var seen: Dictionary = {}
	for found: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (found as MeshInstance3D).mesh
		if mesh == null:
			continue
		for i: int in mesh.get_surface_count():
			var m: Material = mesh.surface_get_material(i)
			seen[m.get_instance_id() if m != null else 0] = true
	return seen.size()


static func _drop(manifest: PackManifest, dir: String) -> void:
	var vid: String = PackManifest.ID_PREFIX + (manifest.id if not manifest.id.is_empty() else dir.get_file())
	unload(vid)


static func _own(node: Node, owner: Node) -> void:
	for child: Node in node.get_children():
		child.owner = owner
		_own(child, owner)
