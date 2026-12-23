## Vehicle packs in the UI (T-027b): the Garage lists installed packs after the roster with a
## badge and DELETE (hidden in 2P until T-027c), opens the Vehicle Library, and the library screen
## renders catalog cards (grid) with the right action per pack.
extends TestCase

const GARAGE: String = "res://ui/garage_screen.tscn"
const INSTALLED: String = PackFixture.ROOT + "/installed"


func before_each() -> void:
	PackFixture.cleanup()


func after_each() -> void:
	PackFixture.cleanup()
	await await_process_frames(1)


func _install_buggy() -> void:
	var zip: String = PackFixture.pack_zip("buggy", "bruiser", PackFixture.KENNEY_GLB)
	assert_eq(PackInstaller.install_zip(zip, "buggy", PackInstaller.file_sha256(zip), INSTALLED),
			PackedStringArray(), "fixture pack installed")


func test_garage_lists_selects_and_deletes_packs() -> void:
	_install_buggy()
	var g: GarageScreen = (load(GARAGE) as PackedScene).instantiate() as GarageScreen
	add_child(g)
	await await_process_frames(2)
	assert_eq(g.car_ids()[-1], "pack.buggy", "pack after the roster")
	assert_true(g.find_child("Card_pack_buggy", true, false) != null, "carousel card")
	assert_true(g.find_child("PackBadge", true, false) != null, "badge")
	g.select_car("pack.buggy")
	assert_eq(g.selected_car, "pack.buggy", "selectable")
	var del: Button = g.find_child("DeletePackBtn", true, false) as Button
	assert_true(del.visible, "DELETE shown for a pack")
	g.select_car(VehicleRegistry.BRUISER)
	assert_false(del.visible, "no DELETE for roster cars")
	g.select_car("pack.buggy")
	var lib: VehicleLibraryScreen = g.packs_ui.open_library()
	await await_process_frames(2)
	assert_eq(lib.status_text(), tr("LIB_NO_URL"), "no catalog URL configured yet")
	lib.closed.emit()
	await await_process_frames(2)
	g.packs_ui.delete_selected()
	assert_false(VehicleRegistry.has("pack.buggy"), "deleted pack unregistered")
	assert_eq(g.selected_car, VehicleRegistry.CRUSHER, "selection back on the roster")
	assert_false(g.car_ids().has("pack.buggy"), "gone from the carousel")
	g.queue_free()


func test_garage_hides_packs_in_2p() -> void:
	_install_buggy()
	var g: GarageScreen = (load(GARAGE) as PackedScene).instantiate() as GarageScreen
	g.include_packs = false
	add_child(g)
	await await_process_frames(2)
	assert_false(g.car_ids().has("pack.buggy"), "no packs in 2P")
	assert_false((g.find_child("LibraryBtn", true, false) as Button).visible, "no library button")
	g.queue_free()


func test_library_cards_follow_install_state() -> void:
	_install_buggy()
	var lib: VehicleLibraryScreen = (load(GaragePacksUi.LIBRARY_SCENE) as PackedScene).instantiate()
	add_child(lib)
	await await_process_frames(1)
	lib.library.packs_root = INSTALLED
	var zip: String = PackFixture.pack_zip("viperish", "viper", "box:")
	var installed: Dictionary = PackFixture.catalog_entry("buggy", zip)
	var fresh: Dictionary = PackFixture.catalog_entry("viperish", zip, 1, "viper")
	lib.library.load_catalog_text(JSON.stringify({"format": 1, "packs": [installed, fresh]}))
	lib.show_catalog("")
	assert_eq(lib.cards.size(), 2, "two cards")
	var b_installed: Button = (lib.cards["buggy"] as Dictionary)["button"] as Button
	var b_fresh: Button = (lib.cards["viperish"] as Dictionary)["button"] as Button
	assert_eq(b_installed.text, tr("LIB_INSTALLED"), "installed label")
	assert_true(b_installed.disabled, "installed button disabled")
	assert_eq(b_fresh.text, tr("LIB_DOWNLOAD"), "download label")
	assert_false(b_fresh.disabled, "download enabled")
	var grid: GridContainer = lib.find_child("Grid", true, false) as GridContainer
	assert_true(grid.columns >= 2, "cards side by side in a grid (%d columns)" % grid.columns)
	assert_true(((lib.cards["viperish"] as Dictionary)["thumb"] as TextureRect).texture == null,
			"placeholder until the server picture arrives, not the base car")
	lib.show_catalog("LIB_OFFLINE")
	assert_eq(lib.status_text(), tr("LIB_OFFLINE"), "offline message")
	assert_eq(lib.cards.size(), 0, "no cards when offline")
	lib.queue_free()


func test_server_dialog_saves_and_refetches() -> void:
	var lib: VehicleLibraryScreen = (load("res://ui/vehicle_library_screen.tscn") as PackedScene).instantiate() as VehicleLibraryScreen
	add_child(lib)
	await await_process_frames(2)
	assert_eq(lib.status_text(), tr("LIB_NO_URL"), "not set up")
	var dlg: LibraryServerDialog = lib.server_dialog
	dlg.open()
	dlg.url_edit.text = "not a url"
	assert_false(dlg.submit(), "bad url keeps the dialog open")
	assert_true(dlg.visible, "still open")
	dlg.url_edit.text = "http://127.0.0.1:9/catalog.json"
	dlg.key_edit.text = "abc"
	assert_true(dlg.submit(), "saved")
	assert_false(dlg.visible, "closed")
	assert_eq(LibraryServer.api_key(), "abc", "key stored")
	assert_eq(lib.library.catalog_url(), "http://127.0.0.1:9/catalog.json", "typed url used")
	assert_eq(lib.status_text(), tr("LIB_LOADING"), "catalog re-fetched")
	dlg.open()
	assert_eq(dlg.key_edit.text, "abc", "dialog shows the saved key")
	assert_true(dlg.key_edit.secret, "masked")
	assert_true(dlg.open_share_qr(), "share qr opens for saved server")
	assert_true(dlg.qr_dialog.visible, "qr dialog shown")
	assert_true(dlg.qr_dialog.qr_rect.texture != null, "qr texture generated")
	var shared_payload: String = dlg.qr_dialog.payload
	dlg.qr_dialog.hide()
	LibraryServer.clear()
	dlg.open()
	assert_false(dlg.apply_qr_payload("not a carwars qr"), "junk qr rejected")
	assert_true(dlg.visible, "stays open on junk qr")
	assert_true(dlg.apply_qr_payload(shared_payload), "valid qr applies and saves")
	assert_false(dlg.visible, "dialog closed after qr apply")
	assert_eq(LibraryServer.url(), "http://127.0.0.1:9/catalog.json", "url restored from qr")
	assert_eq(LibraryServer.api_key(), "abc", "key restored from qr")
	lib.queue_free()
