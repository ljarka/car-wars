## Garage controls for vehicle packs (T-027b, ADR 0023), kept out of `garage_screen.gd`:
## a `VEHICLE LIBRARY` header button that opens `VehicleLibraryScreen` on top of the Garage
## (the Garage reloads its cars when it closes) and a `DELETE` button for the selected pack with
## a confirmation dialog (`PackInstaller.uninstall`). Both hide when packs are not offered.
## Public: `library_btn`, `delete_btn`, `confirm`, `library`, `refresh(selected, packs_on)`,
## `open_library() -> VehicleLibraryScreen`, `delete_selected()` (no dialog; tests).
class_name GaragePacksUi
extends RefCounted

const LIBRARY_SCENE: String = "res://ui/vehicle_library_screen.tscn"

var library_btn: Button
var delete_btn: Button
var confirm: ConfirmationDialog
var library: VehicleLibraryScreen = null

var _garage: GarageScreen
var _selected: String = ""


func _init(garage: GarageScreen, header: Control, info_box: Control, next_btn: Button) -> void:
	_garage = garage
	library_btn = Button.new()
	library_btn.name = "LibraryBtn"
	library_btn.custom_minimum_size = Vector2(0, 62)
	library_btn.add_theme_font_size_override("font_size", 22)
	library_btn.pressed.connect(open_library)
	header.add_child(library_btn)
	header.move_child(library_btn, header.get_child_count() - 2)
	delete_btn = Button.new()
	delete_btn.name = "DeletePackBtn"
	delete_btn.custom_minimum_size = Vector2(0, 52)
	delete_btn.add_theme_font_size_override("font_size", 20)
	delete_btn.pressed.connect(_ask_delete)
	info_box.add_child(delete_btn)
	info_box.move_child(delete_btn, next_btn.get_index())
	confirm = ConfirmationDialog.new()
	confirm.name = "DeletePackConfirm"
	confirm.confirmed.connect(delete_selected)
	garage.add_child(confirm)


func refresh(selected: String, packs_on: bool) -> void:
	_selected = selected
	library_btn.text = TranslationServer.translate("GARAGE_LIBRARY")
	library_btn.visible = packs_on
	delete_btn.text = TranslationServer.translate("GARAGE_DELETE_PACK")
	delete_btn.visible = packs_on and VehicleRegistry.is_pack(selected)


func open_library() -> VehicleLibraryScreen:
	if library != null and is_instance_valid(library):
		return library
	library = (load(LIBRARY_SCENE) as PackedScene).instantiate() as VehicleLibraryScreen
	library.closed.connect(_on_library_closed)
	_garage.add_child(library)
	return library


func delete_selected() -> void:
	if not VehicleRegistry.is_pack(_selected):
		return
	PackInstaller.uninstall(_selected)
	_garage.selected_car = VehicleRegistry.CRUSHER
	_garage.reload_cars()


func _ask_delete() -> void:
	if not VehicleRegistry.is_pack(_selected):
		return
	confirm.title = TranslationServer.translate("GARAGE_DELETE_PACK")
	confirm.dialog_text = TranslationServer.translate("GARAGE_DELETE_CONFIRM") % \
		VehicleRegistry.name_key(_selected)
	confirm.ok_button_text = TranslationServer.translate("GARAGE_DELETE_PACK")
	confirm.cancel_button_text = TranslationServer.translate("LIB_CANCEL")
	confirm.popup_centered()


func _on_library_closed() -> void:
	if library != null and is_instance_valid(library):
		library.queue_free()
	library = null
	_garage.reload_cars()
