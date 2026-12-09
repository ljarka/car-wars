## Capture scene (T-027b): the Garage with an installed vehicle pack selected (badge, DELETE,
## VEHICLE LIBRARY) — or, with `SHOW_LIBRARY`, the Vehicle Library listing a fixture catalog
## (installed / download / needs-game-update rows).
## `./scripts/capture-scene.sh res://tests/capture/vehicle_library_capture.tscn lib.png --frames 60`
## `CARWARS_CAPTURE_LIBRARY=1 ./scripts/capture-scene.sh ...` shows the library screen.
extends Control

const INSTALLED: String = PackFixture.ROOT + "/installed"


func _ready() -> void:
	PackFixture.cleanup()
	var zip: String = PackFixture.pack_zip("dune_buggy", "bruiser", PackFixture.KENNEY_GLB)
	PackInstaller.install_zip(zip, "dune_buggy", PackInstaller.file_sha256(zip), INSTALLED)
	var garage: GarageScreen = (load("res://ui/garage_screen.tscn") as PackedScene).instantiate() as GarageScreen
	add_child(garage)
	garage.select_car("pack.dune_buggy")
	if OS.get_environment("CARWARS_CAPTURE_LIBRARY") != "1":
		return
	var lib: VehicleLibraryScreen = garage.packs_ui.open_library()
	await get_tree().process_frame
	lib.library.packs_root = INSTALLED
	var installed: Dictionary = PackFixture.catalog_entry("dune_buggy", zip)
	installed["name"] = "Dune Buggy"
	var fresh: Dictionary = PackFixture.catalog_entry("road_viper", zip, 1, "viper")
	fresh["name"] = "Road Viper"
	var hover: Dictionary = PackFixture.catalog_entry("hover_sled", zip, 1, "interceptor")
	hover["name"] = "Hover Sled"
	hover["format"] = 2
	lib.library.load_catalog_text(JSON.stringify({"format": 1, "packs": [installed, fresh, hover]}))
	lib.show_catalog("")
