## Online vehicle library, offline parts (T-027b, ADR 0023): catalog parsing, archive rules
## (flat, whitelisted, size caps), atomic install with sha256 (update, failed update keeps the
## old version, uninstall) and the library's per-entry status.
extends TestCase

const INSTALLED: String = PackFixture.ROOT + "/installed"
const SHA_ZERO: String = "0000000000000000000000000000000000000000000000000000000000000000"


func before_each() -> void:
	tick_budget = 600
	PackFixture.cleanup()


func after_each() -> void:
	PackFixture.cleanup()
	PackInstaller.remove_tree(PackInstaller.STAGING_DIR)


func _catalog(entries: Array) -> String:
	return JSON.stringify({"format": 1, "packs": entries})


func test_catalog_parsing() -> void:
	var good: Dictionary = {"id": "buggy", "name": "Buggy", "version": 2, "format": 1, "base": "bruiser",
		"size_bytes": 100, "sha256": SHA_ZERO, "url": "packs/buggy.zip"}
	var newer: Dictionary = good.duplicate()
	newer["id"] = "hover"
	newer["format"] = 2
	var parsed: Dictionary = LibraryCatalog.parse(_catalog([good, newer, {"id": "bad"}, good]))
	var entries: Array = parsed["entries"]
	assert_eq(entries.size(), 2, "malformed + duplicate skipped")
	assert_eq((parsed["problems"] as PackedStringArray).size(), 2, "two problems")
	assert_true(LibraryCatalog.supported(entries[0]), "format 1 supported")
	assert_false(LibraryCatalog.supported(entries[1]), "format 2 needs a game update")
	assert_false((LibraryCatalog.parse("[]")["problems"] as PackedStringArray).is_empty(), "not an object")
	assert_eq(LibraryCatalog.resolve("https://x.org/lib/catalog.json", "packs/a.zip"),
			"https://x.org/lib/packs/a.zip", "relative url")
	assert_eq(LibraryCatalog.resolve("https://x.org/c.json", "https://cdn.org/a.zip"),
			"https://cdn.org/a.zip", "absolute url kept")


func test_entries_over_this_games_caps_are_unsupported() -> void:
	var e: Dictionary = {"id": "ibiza", "name": "Ibiza", "version": 13, "format": 1, "base": "bruiser",
		"size_bytes": 100, "sha256": SHA_ZERO, "url": "packs/ibiza.zip", "triangles": 185381,
		"materials": 20, "glb_bytes": 11000000, "texture_px": 1024}
	var too_big: Dictionary = e.duplicate()
	too_big["id"] = "huge"
	too_big["triangles"] = Tuning.get_int("packs.max_triangles") + 1
	var old: Dictionary = e.duplicate()
	old["id"] = "old"
	for k: String in ["triangles", "materials", "glb_bytes", "texture_px"]:
		old.erase(k)
	var entries: Array = LibraryCatalog.parse(_catalog([e, too_big, old]))["entries"]
	assert_eq(entries.size(), 3, "all parsed")
	assert_true(LibraryCatalog.supported(entries[0]), "185k triangles fit the 200k cap")
	assert_false(LibraryCatalog.supported(entries[1]), "over the triangle cap needs a game update")
	assert_true(LibraryCatalog.supported(entries[2]), "a catalog without the T-052 fields still works")
	assert_eq(int(entries[2]["triangles"]), 0, "absent = 0")
	var header: String = LibraryCatalog.caps_header()
	assert_true(header.begins_with("X-CarWars-Pack-Caps: triangles=%d;" % Tuning.get_int("packs.max_triangles")),
			"caps header: " + header)


func test_archive_rules() -> void:
	var ok_zip: String = PackFixture.pack_zip("arc", "bruiser", "box:")
	var dest: String = PackFixture.ROOT.path_join("out")
	assert_eq(PackArchive.extract(ok_zip, dest), PackedStringArray(), "valid archive")
	assert_true(FileAccess.file_exists(dest.path_join("model.glb")), "model written")
	var script: PackedByteArray = "extends Node".to_utf8_buffer()
	var cases: Dictionary = {"script": {"evil.gd": script}, "folder": {"sub/model.glb": script},
		"pck": {"data.pck": script}, "fake thumb": {"thumb.png": script}}
	for label: String in cases.keys():
		var zip: String = PackFixture.pack_zip("arc_" + label.replace(" ", "_"), "bruiser", "box:", 1, cases[label])
		var out: String = PackFixture.ROOT.path_join("bad_" + label.replace(" ", "_"))
		assert_false(PackArchive.extract(zip, out).is_empty(), "%s rejected" % label)
		assert_false(DirAccess.dir_exists_absolute(out), "%s: nothing written" % label)
	var bare: String = PackFixture.ROOT.path_join("zips/bare.zip")
	PackFixture.write_zip(bare, {"manifest.json": "{}".to_utf8_buffer()})
	assert_false(PackArchive.extract(bare, PackFixture.ROOT.path_join("bare")).is_empty(), "model missing")


func test_install_update_and_uninstall() -> void:
	var v1: String = PackFixture.pack_zip("buggy", "bruiser", "box:", 1)
	var v2: String = PackFixture.pack_zip("buggy", "bruiser", PackFixture.KENNEY_GLB, 2)
	assert_false(PackInstaller.install_zip(v1, "buggy", SHA_ZERO, INSTALLED).is_empty(), "bad hash rejected")
	assert_false(VehicleRegistry.has("pack.buggy"), "not registered after a bad hash")
	assert_eq(PackInstaller.install_zip(v1, "buggy", PackInstaller.file_sha256(v1), INSTALLED),
			PackedStringArray(), "v1 installed")
	assert_eq(PackInstaller.installed_version("buggy", INSTALLED), 1, "v1 on disk")
	assert_true(VehicleRegistry.has("pack.buggy"), "v1 registered")
	var broken: String = PackFixture.pack_zip("buggy", "bruiser", "", 3)
	assert_false(PackInstaller.install_zip(broken, "buggy", PackInstaller.file_sha256(broken), INSTALLED).is_empty(),
			"broken update rejected")
	assert_eq(PackInstaller.installed_version("buggy", INSTALLED), 1, "v1 kept")
	assert_true(VehicleRegistry.has("pack.buggy"), "v1 still registered")
	assert_eq(PackInstaller.install_zip(v2, "buggy", PackInstaller.file_sha256(v2), INSTALLED),
			PackedStringArray(), "v2 installed")
	assert_eq(PackInstaller.installed_version("buggy", INSTALLED), 2, "v2 on disk")
	assert_eq(VehicleRegistry.pack_manifest("pack.buggy").version, 2, "v2 registered")
	assert_false(DirAccess.dir_exists_absolute(PackInstaller.STAGING_DIR.path_join("buggy")), "staging cleaned")
	PackInstaller.uninstall("pack.buggy", INSTALLED)
	assert_false(VehicleRegistry.has("pack.buggy"), "unregistered")
	assert_eq(PackInstaller.installed_version("buggy", INSTALLED), 0, "folder removed")


func test_library_status_and_install_from_file() -> void:
	var lib: VehicleLibrary = VehicleLibrary.new()
	add_child(lib)
	lib.packs_root = INSTALLED
	var v1: String = PackFixture.pack_zip("buggy", "bruiser", "box:", 1)
	var entry: Dictionary = PackFixture.catalog_entry("buggy", v1, 1)
	var future: Dictionary = entry.duplicate()
	future["id"] = "future"
	future["format"] = 2
	assert_eq(lib.load_catalog_text(_catalog([entry, future])), "", "catalog loaded")
	assert_eq(lib.status(lib.entry("buggy")), VehicleLibrary.STATUS_DOWNLOAD, "not installed")
	assert_eq(lib.status(lib.entry("future")), VehicleLibrary.STATUS_UNSUPPORTED, "newer format")
	assert_false(lib.install(lib.entry("future")), "unsupported entry not started")
	assert_eq(lib.install_from_file(lib.entry("buggy"), v1), PackedStringArray(), "installed")
	assert_eq(lib.status(lib.entry("buggy")), VehicleLibrary.STATUS_INSTALLED, "installed")
	var newer: Dictionary = entry.duplicate()
	newer["version"] = 2
	lib.load_catalog_text(_catalog([newer]))
	assert_eq(lib.status(lib.entry("buggy")), VehicleLibrary.STATUS_UPDATE, "update offered")
	assert_eq(lib.load_catalog_text("nope"), "LIB_BAD_CATALOG", "broken catalog")
	lib.queue_free()
