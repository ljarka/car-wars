## Arena pack `.zip` archive extractor (T-056a, mirrors `PackArchive`): strictly whitelisted entries
## (`manifest.json`, `layout.json`, optional `missions.json`, optional `thumb.png`, and optional
## `assets/<safe_name>.glb`). Any script, `.pck`, path traversal, or unknown file rejects the
## whole archive before a single byte is written.
## Public (static): `REQUIRED`, `is_allowed_entry(entry)`, `extract(zip_path, dest_dir) -> PackedStringArray`.
class_name ArenaPackArchive
extends RefCounted

const REQUIRED: PackedStringArray = ["manifest.json", "layout.json"]
const ROOT_OPTIONAL: PackedStringArray = ["missions.json", "thumb.png"]
const MAX_JSON_BYTES: int = 512 * 1024
const MAX_THUMB_BYTES: int = 1024 * 1024
const MAX_GLB_FILES: int = 16
const PNG_SIGNATURE: PackedByteArray = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]
const GLB_MAGIC: PackedByteArray = [0x67, 0x6C, 0x54, 0x46]  # "glTF"


static func is_allowed_entry(entry: String) -> bool:
	if entry.contains("..") or entry.begins_with("/") or entry.contains("\\"):
		return false
	if REQUIRED.has(entry) or ROOT_OPTIONAL.has(entry):
		return true
	if entry.begins_with("assets/") and entry.ends_with(".glb"):
		var fname: String = entry.trim_prefix("assets/")
		if fname.contains("/") or fname.length() < 5 or fname.length() > 64:
			return false
		return true
	return false


static func extract(zip_path: String, dest_dir: String) -> PackedStringArray:
	var problems := PackedStringArray()
	var zip := ZIPReader.new()
	if zip.open(zip_path) != OK:
		problems.append("archive: not a valid .zip")
		return problems
	var names: PackedStringArray = zip.get_files()
	# ZIPPacker (Godot 4.8+) and common zip tools add this bare directory entry; never extracted.
	var dir_at: int = names.find("assets/")
	if dir_at >= 0:
		names.remove_at(dir_at)
	var glb_count: int = 0
	for entry: String in names:
		if not is_allowed_entry(entry):
			problems.append("archive: forbidden entry '%s'" % entry)
		elif entry.ends_with(".glb"):
			glb_count += 1
	if glb_count > MAX_GLB_FILES:
		problems.append("archive: too many .glb files (%d > %d)" % [glb_count, MAX_GLB_FILES])
	for req: String in REQUIRED:
		if not names.has(req):
			problems.append("archive: %s missing" % req)
	var data: Dictionary = {}
	if problems.is_empty():
		for entry: String in names:
			var buf: PackedByteArray = zip.read_file(entry)
			data[entry] = buf
			var msg: String = _entry_problem(entry, buf)
			if not msg.is_empty():
				problems.append(msg)
	zip.close()
	if not problems.is_empty():
		return problems
	DirAccess.make_dir_recursive_absolute(dest_dir)
	for entry: String in data.keys():
		var full_path: String = dest_dir.path_join(entry)
		DirAccess.make_dir_recursive_absolute(full_path.get_base_dir())
		var f: FileAccess = FileAccess.open(full_path, FileAccess.WRITE)
		if f == null:
			problems.append("archive: cannot write %s" % entry)
			return problems
		f.store_buffer(data[entry] as PackedByteArray)
		f.close()
	return problems


static func _entry_problem(entry: String, buf: PackedByteArray) -> String:
	if entry == "thumb.png":
		if buf.size() > MAX_THUMB_BYTES:
			return "archive: thumb.png larger than %d bytes" % MAX_THUMB_BYTES
		if buf.slice(0, PNG_SIGNATURE.size()) != PNG_SIGNATURE or Image.new().load_png_from_buffer(buf) != OK:
			return "archive: thumb.png is not a PNG"
		return ""
	if entry.ends_with(".glb"):
		var cap: int = Tuning.get_int("packs.max_glb_mb") * PackLoader.MB
		if buf.size() > cap:
			return "archive: %s larger than %d bytes" % [entry, cap]
		if buf.size() < 4 or buf.slice(0, 4) != GLB_MAGIC:
			return "archive: %s is not a binary glTF (.glb)" % entry
		return ""
	if buf.size() > MAX_JSON_BYTES:
		return "archive: %s larger than %d bytes" % [entry, MAX_JSON_BYTES]
	return ""
