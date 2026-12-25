## `VehicleLibrary` without a network (T-027c): answers the catalog and the download from a pack
## zip built by `PackFixture`. No `class_name` (script-leak gotcha, `game/net/AGENTS.md`).
## Public: `zip_path`, `catalog` (entries), `fail_with` (non-empty = the install fails),
## `hold` (true = the download never finishes by itself), `installs`, `cancels`, `finish()`.
extends VehicleLibrary

var zip_path: String = ""
var catalog: Array[Dictionary] = []
var fail_with: String = ""
var hold: bool = false
var installs: int = 0
var cancels: int = 0


func fetch_catalog() -> void:
	entries = catalog
	catalog_loaded.emit("")


func install(e: Dictionary) -> bool:
	installs += 1
	busy_id = str(e["id"])
	_busy_entry = e
	if not hold:
		finish()
	return true


func finish() -> void:
	var e: Dictionary = _busy_entry
	_finish_busy()
	var problems: PackedStringArray = PackedStringArray([fail_with])
	if fail_with.is_empty():
		problems = install_from_file(e, zip_path)
	install_finished.emit(str(e["id"]), problems)


func cancel() -> void:
	if not busy_id.is_empty():
		cancels += 1
	super.cancel()
