## T-027b over real sockets: the Vehicle Library fetches `catalog.json` from a local HTTP server,
## downloads a pack zip (relative url), verifies + installs it, and reports a damaged download
## (sha256 mismatch) and an unreachable server as errors instead of installing anything.
extends TestCase

const INSTALLED: String = PackFixture.ROOT + "/installed"
const URL_FILE: String = VehicleLibrary.URL_OVERRIDE_FILE

var _server: TinyHttpServer
var _lib: VehicleLibrary
var _port: int = 0


func before_each() -> void:
	PackFixture.cleanup()
	_server = TinyHttpServer.new()
	add_child(_server)
	_port = _server.start()
	_lib = VehicleLibrary.new()
	_lib.packs_root = INSTALLED
	add_child(_lib)


func after_each() -> void:
	_server.stop()
	_server.queue_free()
	_lib.queue_free()
	DirAccess.remove_absolute(URL_FILE)
	PackFixture.cleanup()
	await await_process_frames(1)


func _point_at(path: String) -> void:
	var f: FileAccess = FileAccess.open(URL_FILE, FileAccess.WRITE)
	f.store_string("http://127.0.0.1:%d%s" % [_port, path])
	f.close()


func _wait(done: Callable, ms: int = 5000) -> void:
	var deadline: int = Time.get_ticks_msec() + ms
	while not done.call() and Time.get_ticks_msec() < deadline:
		await await_process_frames(1)


func test_catalog_download_and_install() -> void:
	assert_true(_port > 0, "server listening")
	var zip: String = PackFixture.pack_zip("buggy", "bruiser", PackFixture.KENNEY_GLB)
	var entry: Dictionary = PackFixture.catalog_entry("buggy", zip)
	entry["url"] = "packs/buggy.zip"
	var bad: Dictionary = entry.duplicate()
	bad["id"] = "damaged"
	bad["url"] = "packs/damaged.zip"
	_server.routes["/lib/catalog.json"] = JSON.stringify({"format": 1, "packs": [entry, bad]}).to_utf8_buffer()
	_server.routes["/lib/packs/buggy.zip"] = FileAccess.get_file_as_bytes(zip)
	_server.routes["/lib/packs/damaged.zip"] = FileAccess.get_file_as_bytes(zip)  # sha of "buggy"
	_point_at("/lib/catalog.json")
	var errors: Array[String] = []
	_lib.catalog_loaded.connect(func(err: String) -> void: errors.append(err))
	_lib.fetch_catalog()
	await _wait(func() -> bool: return not errors.is_empty())
	assert_eq(errors, ["" as String], "catalog loaded")
	assert_eq(_lib.entries.size(), 2, "two entries")
	var finished: Dictionary = {}
	_lib.install_finished.connect(func(id: String, problems: PackedStringArray) -> void: finished[id] = problems)
	assert_true(_lib.install(_lib.entry("buggy")), "download started")
	await _wait(func() -> bool: return finished.has("buggy"))
	assert_eq(finished.get("buggy"), PackedStringArray(), "installed without problems")
	assert_true(VehicleRegistry.has("pack.buggy"), "registered")
	assert_eq(_lib.status(_lib.entry("buggy")), VehicleLibrary.STATUS_INSTALLED, "status installed")
	assert_true(_lib.install(_lib.entry("damaged")), "second download started")
	await _wait(func() -> bool: return finished.has("damaged"))
	assert_false((finished.get("damaged", PackedStringArray()) as PackedStringArray).is_empty(), "id/sha mismatch rejected")
	assert_false(VehicleRegistry.has("pack.damaged"), "damaged pack not installed")


func test_unreachable_server_reports_offline() -> void:
	_server.stop()
	_point_at("/lib/catalog.json")
	var errors: Array[String] = []
	_lib.catalog_loaded.connect(func(err: String) -> void: errors.append(err))
	_lib.fetch_catalog()
	await _wait(func() -> bool: return not errors.is_empty())
	assert_eq(errors, ["LIB_OFFLINE" as String], "offline reported")
