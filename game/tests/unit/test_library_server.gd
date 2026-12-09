## T-027d: the Vehicle Library server URL + API key typed in the game persist, win over the debug
## override file / project setting, reject non-http URLs, and the key goes only to the catalog host.
extends TestCase


func before_each() -> void:
	PackFixture.cleanup()


func after_each() -> void:
	DirAccess.remove_absolute(VehicleLibrary.URL_OVERRIDE_FILE)
	PackFixture.cleanup()


func test_save_load_and_reject_bad_urls() -> void:
	assert_eq(LibraryServer.url(), "", "nothing saved yet")
	assert_true(LibraryServer.save("  https://cars.example.com/lib/catalog.json ", " s3cret "), "saved")
	assert_eq(LibraryServer.url(), "https://cars.example.com/lib/catalog.json", "url trimmed")
	assert_eq(LibraryServer.api_key(), "s3cret", "key trimmed")
	assert_false(LibraryServer.save("ftp://cars.example.com/catalog.json", "x"), "ftp rejected")
	assert_false(LibraryServer.save("not a url", "x"), "spaces rejected")
	assert_eq(LibraryServer.api_key(), "s3cret", "a rejected save keeps the old values")
	assert_true(LibraryServer.save("", ""), "empty url clears")
	assert_eq(LibraryServer.url(), "", "cleared")


func test_typed_url_wins() -> void:
	var lib: VehicleLibrary = VehicleLibrary.new()
	var f: FileAccess = FileAccess.open(VehicleLibrary.URL_OVERRIDE_FILE, FileAccess.WRITE)
	f.store_string("http://10.0.2.2:8765/catalog.json")
	f.close()
	assert_eq(lib.catalog_url(), "http://10.0.2.2:8765/catalog.json", "debug file without a typed url")
	LibraryServer.save("https://cars.example.com/catalog.json", "")
	assert_eq(lib.catalog_url(), "https://cars.example.com/catalog.json", "typed url first")
	lib.free()


func test_key_only_to_the_catalog_origin() -> void:
	var cat: String = "https://cars.example.com:8443/lib/catalog.json"
	var h: PackedStringArray = LibraryServer.headers_for("https://cars.example.com:8443/lib/packs/a.zip", cat, "k1")
	assert_eq(h, PackedStringArray(["Authorization: Bearer k1", "X-API-Key: k1"]), "same origin gets the key")
	assert_eq(LibraryServer.headers_for("https://CARS.example.com:8443/x.png", cat, "k1").size(), 2, "host case-insensitive")
	assert_true(LibraryServer.headers_for("https://evil.example.com/a.zip", cat, "k1").is_empty(), "other host")
	assert_true(LibraryServer.headers_for("https://cars.example.com/a.zip", cat, "k1").is_empty(), "other port")
	assert_true(LibraryServer.headers_for("http://cars.example.com:8443/a.zip", cat, "k1").is_empty(), "other scheme")
	assert_true(LibraryServer.headers_for("https://cars.example.com:8443@evil.com/a.zip", cat, "k1").is_empty(),
			"userinfo trick")
	assert_true(LibraryServer.headers_for(cat, cat, "").is_empty(), "no key, no headers")


func test_bare_server_address_becomes_catalog_url() -> void:
	assert_eq(LibraryServer.normalize("192.168.0.10:8765"), "http://192.168.0.10:8765/catalog.json", "bare ip:port")
	assert_eq(LibraryServer.normalize(" http://h:8765/ "), "http://h:8765/catalog.json", "trailing slash")
	assert_eq(LibraryServer.normalize("https://h/lib"), "https://h/lib/catalog.json", "folder")
	assert_eq(LibraryServer.normalize("https://h/lib/cars.json"), "https://h/lib/cars.json", "full file kept")
	assert_eq(LibraryServer.normalize(""), "", "empty stays empty")
	assert_true(LibraryServer.save("cars.example.com", "k"), "bare host accepted")
	assert_eq(LibraryServer.url(), "http://cars.example.com/catalog.json", "stored normalized")
