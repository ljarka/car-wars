## Vehicle pack archive (ADR 0023 item 1, T-027b): a flat `.zip` holding only `manifest.json`,
## `model.glb` and optionally `thumb.png`. Anything else — scripts, `.pck`, folders, other files —
## rejects the whole archive before a single byte is written. Size checks: the model against
## `packs.max_glb_mb`, the manifest and thumbnail against small fixed caps (not gameplay numbers).
## Public (static): `ALLOWED`, `REQUIRED`, `extract(zip_path, dest_dir) -> PackedStringArray`.
class_name PackArchive
extends RefCounted

const ALLOWED: PackedStringArray = ["manifest.json", "model.glb", "thumb.png"]
const REQUIRED: PackedStringArray = ["manifest.json", "model.glb"]
const MAX_MANIFEST_BYTES: int = 64 * 1024
const MAX_THUMB_BYTES: int = 1024 * 1024
const PNG_SIGNATURE: PackedByteArray = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]


static func extract(zip_path: String, dest_dir: String) -> PackedStringArray:
	var problems: PackedStringArray = PackedStringArray()
	var zip: ZIPReader = ZIPReader.new()
	if zip.open(zip_path) != OK:
		problems.append("archive: not a valid .zip")
		return problems
	var names: PackedStringArray = zip.get_files()
	for entry: String in names:
		if not ALLOWED.has(entry):
			problems.append("archive: forbidden entry '%s'" % entry)
	for entry: String in REQUIRED:
		if not names.has(entry):
			problems.append("archive: %s missing" % entry)
	var data: Dictionary = {}
	if problems.is_empty():
		for entry: String in names:
			data[entry] = zip.read_file(entry)
			var msg: String = _size_problem(entry, (data[entry] as PackedByteArray).size())
			if not msg.is_empty():
				problems.append(msg)
	zip.close()
	if data.has("thumb.png") and problems.is_empty():
		var png: PackedByteArray = data["thumb.png"]
		if png.slice(0, PNG_SIGNATURE.size()) != PNG_SIGNATURE or Image.new().load_png_from_buffer(png) != OK:
			problems.append("archive: thumb.png is not a PNG")
	if not problems.is_empty():
		return problems
	DirAccess.make_dir_recursive_absolute(dest_dir)
	for entry: String in data.keys():
		var f: FileAccess = FileAccess.open(dest_dir.path_join(entry), FileAccess.WRITE)
		if f == null:
			problems.append("archive: cannot write %s" % entry)
			return problems
		f.store_buffer(data[entry])
		f.close()
	return problems


static func _size_problem(entry: String, size: int) -> String:
	var cap: int = MAX_MANIFEST_BYTES if entry == "manifest.json" else MAX_THUMB_BYTES
	if entry == "model.glb":
		cap = Tuning.get_int("packs.max_glb_mb") * PackLoader.MB
	return "archive: %s larger than %d bytes" % [entry, cap] if size > cap else ""
