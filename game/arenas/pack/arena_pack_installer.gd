## Installs and uninstalls downloaded arena packs under `user://arena_packs/<id>/` (T-056a,
## mirrors `PackInstaller`): SHA-256 check, staging extract, validation via `ArenaPackLoader`,
## atomic replace (a failed update leaves the existing version intact).
## Public (static): `install_zip(zip_path, expected_id, sha256, root := PACKS_DIR)`,
## `uninstall(arena_id, root := PACKS_DIR)`, `installed_version(id, root := PACKS_DIR) -> int`.
class_name ArenaPackInstaller
extends RefCounted


static func install_zip(
	zip_path: String,
	expected_id: String,
	expected_sha256: String,
	root: String = ArenaPackLoader.PACKS_DIR,
) -> PackedStringArray:
	var problems := PackedStringArray()
	if not ArenaPackManifest.valid_id(expected_id):
		problems.append("install: invalid pack id '%s'" % expected_id)
		return problems
	if not expected_sha256.is_empty():
		var actual: String = PackInstaller.file_sha256(zip_path)
		if actual != expected_sha256.to_lower():
			problems.append("install: sha256 mismatch (got %s)" % actual)
			return problems
	var stage: String = root.path_join(".staging_%s_%d" % [expected_id, Time.get_ticks_msec()])
	PackInstaller.remove_tree(stage)
	problems = ArenaPackArchive.extract(zip_path, stage)
	if not problems.is_empty():
		PackInstaller.remove_tree(stage)
		return problems
	var check: Dictionary = ArenaPackLoader.validate_dir(stage)
	var check_probs: PackedStringArray = check["problems"] as PackedStringArray
	if not check_probs.is_empty():
		PackInstaller.remove_tree(stage)
		return check_probs
	var manifest: ArenaPackManifest = check["manifest"] as ArenaPackManifest
	if manifest.id != expected_id:
		PackInstaller.remove_tree(stage)
		return PackedStringArray(["install: manifest id '%s' != expected '%s'" % [manifest.id, expected_id]])
	var target: String = root.path_join(expected_id)
	var backup: String = root.path_join(".backup_%s_%d" % [expected_id, Time.get_ticks_msec()])
	var had_old: bool = DirAccess.dir_exists_absolute(target)
	if had_old:
		DirAccess.rename_absolute(target, backup)
	if DirAccess.rename_absolute(stage, target) != OK:
		if had_old:
			DirAccess.rename_absolute(backup, target)
		PackInstaller.remove_tree(stage)
		return PackedStringArray(["install: could not move staging folder into place"])
	if had_old:
		PackInstaller.remove_tree(backup)
	return ArenaPackLoader.load_pack(target)


static func uninstall(arena_id: String, root: String = ArenaPackLoader.PACKS_DIR) -> bool:
	var raw_id: String = arena_id.trim_prefix("pack.")
	if not ArenaPackManifest.valid_id(raw_id):
		return false
	ArenaPackLoader.unload("pack.%s" % raw_id)
	var dir_path: String = root.path_join(raw_id)
	if DirAccess.dir_exists_absolute(dir_path):
		PackInstaller.remove_tree(dir_path)
		return true
	return false


static func installed_version(raw_id: String, root: String = ArenaPackLoader.PACKS_DIR) -> int:
	var mpath: String = root.path_join(raw_id).path_join("manifest.json")
	if not FileAccess.file_exists(mpath):
		return 0
	var res: Dictionary = ArenaPackManifest.parse(FileAccess.get_file_as_string(mpath))
	var m: ArenaPackManifest = res["manifest"] as ArenaPackManifest
	return m.version if m != null else 0
