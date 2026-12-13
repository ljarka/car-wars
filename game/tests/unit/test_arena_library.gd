## T-056b: `ArenaLibrary` catalog parsing, status, URL derivation, Cars/Arenas tab switcher in
## `VehicleLibraryScreen`, and `ArenaSelectScreen` library button (hidden in 2P).
extends TestCase

const SAMPLE_SHA: String = "a14e696296531c5c134eaead9c3401e7b1f2b98d2300fd6a3bce6ff129cc96e7"


func test_arena_catalog_parsing_and_status() -> void:
	var raw: String = JSON.stringify({
		"format": 1,
		"packs": [
			{"id": "warsaw_bemowo", "name": "Warszawa · Bemowo", "version": 1, "format": 1,
				"palette": "warsaw", "missions_only": false, "has_missions": true,
				"description": "Bemowo estate", "size_bytes": 12345, "sha256": SAMPLE_SHA,
				"url": "packs/warsaw_bemowo-v1.zip", "thumb_url": "thumbs/warsaw_bemowo.png"},
			{"id": "future_arena", "name": "Future", "version": 1, "format": 99,
				"palette": "warsaw", "size_bytes": 1000, "sha256": SAMPLE_SHA,
				"url": "packs/future-v1.zip"},
			{"id": "Bad-Id!", "name": "Bad", "version": 1, "format": 1,
				"size_bytes": 1000, "sha256": SAMPLE_SHA, "url": "packs/bad.zip"},
		],
	})
	var parsed: Dictionary = ArenaLibrary.parse_catalog(raw)
	var entries: Array[Dictionary] = parsed["entries"]
	assert_eq(entries.size(), 2, "valid + future entries kept; bad id dropped")
	assert_eq((parsed["problems"] as PackedStringArray).size(), 1, "bad entry reported")
	var lib := ArenaLibrary.new()
	lib.packs_root = "user://test_arena_lib_empty"
	add_child(lib)
	assert_eq(lib.load_catalog_text(raw), "", "loads cleanly")
	assert_eq(lib.status(lib.entry("warsaw_bemowo")), ArenaLibrary.STATUS_DOWNLOAD, "not installed -> download")
	assert_eq(lib.status(lib.entry("future_arena")), ArenaLibrary.STATUS_UNSUPPORTED, "future format -> unsupported")
	lib.queue_free()


func test_library_screen_switches_between_cars_and_arenas() -> void:
	var screen: VehicleLibraryScreen = (load(GaragePacksUi.LIBRARY_SCENE) as PackedScene).instantiate() as VehicleLibraryScreen
	add_child(screen)
	await await_process_frames(1)
	assert_eq(screen.active_tab, VehicleLibraryScreen.TAB_VEHICLES, "defaults to Cars tab")
	screen.set_tab(VehicleLibraryScreen.TAB_ARENAS)
	assert_eq(screen.active_tab, VehicleLibraryScreen.TAB_ARENAS, "switches to Arenas tab")
	var raw: String = JSON.stringify({
		"format": 1,
		"packs": [{
			"id": "warsaw_bemowo", "name": "Warszawa · Bemowo", "version": 1, "format": 1,
			"palette": "warsaw", "missions_only": false, "has_missions": true,
			"description": "Bemowo", "size_bytes": 5000, "sha256": SAMPLE_SHA,
			"url": "packs/warsaw_bemowo-v1.zip",
		}],
	})
	screen.arena_library.packs_root = "user://test_arena_lib_ui"
	screen.arena_library.load_catalog_text(raw)
	screen.show_catalog("")
	assert_true(screen.cards.has("warsaw_bemowo"), "arena card created")
	var del_btn: Button = (screen.cards["warsaw_bemowo"] as Dictionary)["delete"] as Button
	assert_true(del_btn != null and not del_btn.visible, "delete hidden while not installed")
	screen.set_tab(VehicleLibraryScreen.TAB_VEHICLES)
	assert_eq(screen.active_tab, VehicleLibraryScreen.TAB_VEHICLES, "switches back to Cars tab")
	screen.queue_free()


func test_arena_select_library_button_hidden_in_2p_and_opens_arenas_tab() -> void:
	var sel: ArenaSelectScreen = (load("res://ui/arena_select_screen.tscn") as PackedScene).instantiate() as ArenaSelectScreen
	add_child(sel)
	await await_process_frames(1)
	var btn: Button = sel.get_node("Safe/VBox/Header/LibraryBtn") as Button
	assert_true(btn.visible, "library button visible in 1P")
	var lib: VehicleLibraryScreen = sel.open_library()
	await await_process_frames(1)
	assert_eq(lib.active_tab, VehicleLibraryScreen.TAB_ARENAS, "opens directly on Arenas tab")
	lib.closed.emit()
	await await_process_frames(1)
	sel.for_2p = true
	sel.refresh_labels()
	assert_false(btn.visible, "library button hidden in 2P")
	sel.queue_free()
