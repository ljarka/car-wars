## Load checks run before any test (ADR 0006 item 2): every `.gd` must compile, every
## `.tscn`/`.tres` must load and every scene must instantiate, without any engine error.
## Public (static): `find_files(exts) -> PackedStringArray`, `check_script(path) -> String`,
## `check_script_source(source) -> String`, `check_resource(path) -> String`, `run_all(counter)`.
## Each check returns "" on success or a failure message. `check_resource` also fails on engine
## warnings (e.g. "Parent path ... has vanished" for a broken hand-written scene).
class_name LoadChecker
extends RefCounted

## Third-party addons are skipped; our own addon is checked (ADR 0006).
const OWN_ADDONS: PackedStringArray = ["carwars_nearby"]

static var counter: ErrorCounter = null


static func find_files(exts: PackedStringArray, dir: String = "res://") -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var da: DirAccess = DirAccess.open(dir)
	if da == null or FileAccess.file_exists(dir.path_join(".gdignore")):
		return out  # Godot's import also skips .gdignore folders (e.g. android/build template).
	for sub: String in da.get_directories():
		if sub.begins_with("."):
			continue
		if dir == "res://addons/" and not OWN_ADDONS.has(sub):
			continue
		out.append_array(find_files(exts, dir.path_join(sub) + "/"))
	for file: String in da.get_files():
		if exts.has(file.get_extension()):
			out.append(dir.path_join(file))
	out.sort()
	return out


static func check_script(path: String) -> String:
	var before: int = _errors()
	var script: Script = ResourceLoader.load(path, "Script") as Script
	if script == null:
		return "script failed to load"
	if not script.can_instantiate() and not script.is_abstract():
		return "script does not compile"
	return _error_delta(before)


static func check_script_source(source: String) -> String:
	var before: int = _errors()
	var script: GDScript = GDScript.new()
	script.source_code = source
	var err: Error = script.reload()
	if err != OK:
		return "script does not compile (%s)" % error_string(err)
	return _error_delta(before)


static func check_resource(path: String, cache_mode: ResourceLoader.CacheMode =
		ResourceLoader.CACHE_MODE_REUSE) -> String:
	var before: int = _errors()
	var warnings_before: int = counter.warnings() if counter != null else 0
	var res: Resource = ResourceLoader.load(path, "", cache_mode)
	if res == null:
		return "resource failed to load"
	var scene: PackedScene = res as PackedScene
	if scene != null:
		if not scene.can_instantiate():
			return "scene cannot be instantiated"
		var node: Node = scene.instantiate()
		if node == null:
			return "scene instantiate() returned null"
		node.free()
	var warned: int = (counter.warnings() if counter != null else 0) - warnings_before
	if warned > 0:
		return "%d engine warning(s) while loading/instantiating" % warned
	return _error_delta(before)


## Checks every script, then every scene/resource. Returns the failure lines.
static func run_all() -> PackedStringArray:
	var problems: PackedStringArray = PackedStringArray()
	var scripts: PackedStringArray = find_files(PackedStringArray(["gd"]))
	for path: String in scripts:
		var msg: String = check_script(path)
		if msg != "":
			problems.append("%s: %s" % [path, msg])
	var resources: PackedStringArray = find_files(PackedStringArray(["tscn", "tres"]))
	for path: String in resources:
		var msg: String = check_resource(path)
		if msg != "":
			problems.append("%s: %s" % [path, msg])
	print("LOAD CHECK: %d scripts, %d scenes/resources, %d problem(s)" % [
		scripts.size(), resources.size(), problems.size()])
	return problems


static func _errors() -> int:
	return counter.total() if counter != null else 0


static func _error_delta(before: int) -> String:
	var delta: int = _errors() - before
	return "" if delta == 0 else "%d engine error(s) while loading" % delta
