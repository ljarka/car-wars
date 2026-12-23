## Capture scene (T-027b): the Garage with an installed vehicle pack selected (badge, DELETE,
## VEHICLE LIBRARY) — or, with `SHOW_LIBRARY`, the Vehicle Library listing a fixture catalog
## (installed / download / needs-game-update cards).
## `./scripts/capture-scene.sh res://tests/capture/vehicle_library_capture.tscn lib.png --frames 60`
## `CARWARS_CAPTURE_LIBRARY=1 ./scripts/capture-scene.sh ...` shows the library screen;
## `CARWARS_CAPTURE_LIBRARY=server` also opens the SERVER dialog (T-027d);
## `CARWARS_CAPTURE_LIBRARY=live` + `CARWARS_CAPTURE_URL` / `CARWARS_CAPTURE_KEY` loads a real server.
extends Control

const INSTALLED: String = PackFixture.ROOT + "/installed"


func _ready() -> void:
	PackFixture.cleanup()
	var zip: String = PackFixture.pack_zip("dune_buggy", "bruiser", PackFixture.KENNEY_GLB)
	PackInstaller.install_zip(zip, "dune_buggy", PackInstaller.file_sha256(zip), INSTALLED)
	var garage: GarageScreen = (load("res://ui/garage_screen.tscn") as PackedScene).instantiate() as GarageScreen
	add_child(garage)
	garage.select_car("pack.dune_buggy")
	var mode: String = OS.get_environment("CARWARS_CAPTURE_LIBRARY")
	if mode != "1" and mode != "server" and mode != "qr" and mode != "live":
		return
	var lib: VehicleLibraryScreen = garage.packs_ui.open_library()
	await get_tree().process_frame
	lib.library.packs_root = INSTALLED
	if mode == "live":
		LibraryServer.save(OS.get_environment("CARWARS_CAPTURE_URL"), OS.get_environment("CARWARS_CAPTURE_KEY"))
		lib.reload()
		return
	var installed: Dictionary = PackFixture.catalog_entry("dune_buggy", zip)
	installed["name"] = "Dune Buggy"
	var fresh: Dictionary = PackFixture.catalog_entry("road_viper", zip, 1, "viper")
	fresh["name"] = "Road Viper"
	var hover: Dictionary = PackFixture.catalog_entry("hover_sled", zip, 1, "interceptor")
	hover["name"] = "Hover Sled"
	hover["format"] = 2
	lib.library.load_catalog_text(JSON.stringify({"format": 1, "packs": [installed, fresh, hover]}))
	lib.show_catalog("")
	if mode == "server" or mode == "qr":
		lib.server_dialog.open()
		lib.server_dialog.url_edit.text = "https://cars.example.com/catalog.json"
		lib.server_dialog.key_edit.text = "my-very-long-secret-api-key-1234567890"
		if mode == "qr":
			lib.server_dialog.open_share_qr()
