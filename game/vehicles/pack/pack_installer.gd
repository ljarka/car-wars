## Installs a downloaded pack archive atomically (T-027b, ADR 0023 item 8): the zip's `sha256` must
## match the catalog, it is extracted into a staging folder and fully validated there (manifest,
## physics, model limits), and only then replaces `PACKS_DIR/<id>/`. A failed update leaves the
## installed version in place (and registered). Uninstall unregisters and deletes the folder.
## Public (static): `STAGING_DIR`, `install_zip(zip_path, id, sha256, root) -> PackedStringArray`,
## `uninstall(vehicle_id, root)`, `installed_version(id, root) -> int` (0 = not installed),
## `installed_sha256(dir) -> String`, `file_sha256(path) -> String`, `remove_tree(path)`.
class_name PackInstaller
extends RefCounted

const STAGING_DIR: String = "user://vehicle_packs_staging"
## Written beside the manifest: the zip checksum, so 2P peers can compare packs (T-027c).
const SHA_FILE: String = "source.sha256"
const HASH_CHUNK: int = 64 * 1024


static func install_zip(zip_path: String, id: String, sha256: String,
		root: String = PackLoader.PACKS_DIR) -> PackedStringArray:
	if not PackManifest.valid_id(id):
		return PackedStringArray(["install: bad pack id '%s'" % id])
	var got: String = file_sha256(zip_path)
	if got.is_empty() or got != sha256.to_lower():
		return PackedStringArray(["install: checksum mismatch (download damaged or changed)"])
	var stage: String = STAGING_DIR.path_join(id)
	remove_tree(stage)
	var problems: PackedStringArray = PackArchive.extract(zip_path, stage)
	if problems.is_empty():
		problems = PackLoader.load_pack(stage)
	var final_dir: String = root.path_join(id)
	if not problems.is_empty():
		remove_tree(stage)
		if DirAccess.dir_exists_absolute(final_dir):
			PackLoader.load_pack(final_dir)  # the failed check unregistered the installed version
		return problems
	var sha_file: FileAccess = FileAccess.open(stage.path_join(SHA_FILE), FileAccess.WRITE)
	if sha_file != null:
		sha_file.store_string(got)
		sha_file.close()
	PackLoader.unload(PackManifest.ID_PREFIX + id)
	remove_tree(final_dir)
	DirAccess.make_dir_recursive_absolute(root)
	if DirAccess.rename_absolute(stage, final_dir) != OK:
		remove_tree(stage)
		return PackedStringArray(["install: cannot move the pack into place"])
	return PackLoader.load_pack(final_dir)


static func uninstall(vehicle_id: String, root: String = PackLoader.PACKS_DIR) -> void:
	PackLoader.unload(vehicle_id)
	var id: String = vehicle_id.trim_prefix(PackManifest.ID_PREFIX)
	if PackManifest.valid_id(id):
		remove_tree(root.path_join(id))


static func installed_version(id: String, root: String = PackLoader.PACKS_DIR) -> int:
	var text: String = FileAccess.get_file_as_string(root.path_join(id).path_join(PackLoader.MANIFEST))
	var m: PackManifest = PackManifest.new()
	return m.version if not text.is_empty() and m.parse(text).is_empty() else 0


## Checksum of the zip a pack folder came from; "" when it was installed before T-027c.
static func installed_sha256(dir: String) -> String:
	var path: String = dir.path_join(SHA_FILE)
	return FileAccess.get_file_as_string(path).strip_edges() if FileAccess.file_exists(path) else ""


static func file_sha256(path: String) -> String:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var ctx: HashingContext = HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	while f.get_position() < f.get_length():
		ctx.update(f.get_buffer(HASH_CHUNK))
	f.close()
	return ctx.finish().hex_encode()


static func remove_tree(path: String) -> void:
	var dir: DirAccess = DirAccess.open(path)
	if dir == null:
		return
	for sub: String in dir.get_directories():
		remove_tree(path.path_join(sub))
	for file: String in dir.get_files():
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)
