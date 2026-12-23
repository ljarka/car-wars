## Online Library (`ui:vehicle_library`, T-027b + T-056b, ADR 0023): unified browser with a
## Cars / Arenas tab switcher (`TAB_VEHICLES` / `TAB_ARENAS`). Reuses one `LibraryServer` URL +
## API key (`SERVER` button). Vehicle cards show model thumb, base car, physics summary, and
## `DOWNLOAD` / `INSTALLED` / `UPDATE` / `UPDATE THE GAME`; arena cards show arena thumb, mode
## badge, description, download/update, and `DELETE` when installed.
## Public: `REF_ID`, `TAB_VEHICLES`, `TAB_ARENAS`, signal `closed`, `initial_tab`, `active_tab`,
## `library` (`VehicleLibrary`), `arena_library` (`ArenaLibrary`), `cards`, `server_dialog`,
## `set_tab(tab)`, `status_text()`, `show_catalog(error)`, `press(id)`, `delete_arena(id)`, `reload()`.
class_name VehicleLibraryScreen
extends Control

const REF_ID: String = "ui:vehicle_library"
const TAB_VEHICLES: String = "vehicles"
const TAB_ARENAS: String = "arenas"
const GRID_SEPARATION: float = 16.0
const BUTTON_KEYS: Dictionary = {
	VehicleLibrary.STATUS_DOWNLOAD: "LIB_DOWNLOAD", VehicleLibrary.STATUS_INSTALLED: "LIB_INSTALLED",
	VehicleLibrary.STATUS_UPDATE: "LIB_UPDATE", VehicleLibrary.STATUS_UNSUPPORTED: "LIB_UNSUPPORTED",
}

signal closed

var initial_tab: String = TAB_VEHICLES
var active_tab: String = TAB_VEHICLES
var library: VehicleLibrary = null
var arena_library: ArenaLibrary = null
var cards: Dictionary = {}
var server_dialog: LibraryServerDialog = null

@onready var _back_btn: Button = $Safe/VBox/Header/BackBtn
@onready var _server_btn: Button = $Safe/VBox/Header/ServerBtn
@onready var _title: Label = $Safe/VBox/Header/Title
@onready var _veh_tab_btn: Button = $Safe/VBox/TabRow/VehiclesTabBtn
@onready var _arena_tab_btn: Button = $Safe/VBox/TabRow/ArenasTabBtn
@onready var _status: Label = $Safe/VBox/Status
@onready var _scroll: ScrollContainer = $Safe/VBox/Scroll
@onready var _grid: GridContainer = $Safe/VBox/Scroll/Grid


func _ready() -> void:
	active_tab = initial_tab
	library = VehicleLibrary.new()
	add_child(library)
	arena_library = ArenaLibrary.new()
	add_child(arena_library)
	_wire_library(library, TAB_VEHICLES)
	_wire_library(arena_library, TAB_ARENAS)
	_back_btn.pressed.connect(_close)
	_scroll.resized.connect(_fit_columns)
	_veh_tab_btn.pressed.connect(func() -> void: set_tab(TAB_VEHICLES))
	_arena_tab_btn.pressed.connect(func() -> void: set_tab(TAB_ARENAS))
	_back_btn.text = tr("SETTINGS_BACK")
	_server_btn.text = tr("LIB_SERVER")
	_veh_tab_btn.text = tr("LIB_TAB_VEHICLES")
	_arena_tab_btn.text = tr("LIB_TAB_ARENAS")
	server_dialog = LibraryServerDialog.new()
	add_child(server_dialog)
	server_dialog.saved.connect(reload)
	_server_btn.pressed.connect(server_dialog.open)
	_refresh_tab_header()
	reload()


func set_tab(tab: String) -> void:
	if (tab != TAB_VEHICLES and tab != TAB_ARENAS) or active_tab == tab:
		return
	library.cancel()
	arena_library.cancel()
	active_tab = tab
	_refresh_tab_header()
	reload()


func reload() -> void:
	library.cancel()
	arena_library.cancel()
	_status.text = tr("LIB_LOADING")
	if active_tab == TAB_ARENAS:
		arena_library.fetch_catalog()
	else:
		library.fetch_catalog()


func status_text() -> String:
	return _status.text


func show_catalog(error: String) -> void:
	for child: Node in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	cards.clear()
	if not error.is_empty():
		_status.text = tr(error)
		return
	var is_arena: bool = active_tab == TAB_ARENAS
	var list: Array[Dictionary] = arena_library.entries if is_arena else library.entries
	_status.text = tr("LIB_ARENA_EMPTY" if is_arena else "LIB_EMPTY") if list.is_empty() \
		else tr("LIB_ARENA_HINT" if is_arena else "LIB_HINT")
	for e: Dictionary in list:
		var id: String = str(e["id"])
		var card: Dictionary = LibraryCardBuilder.build_card(e, is_arena,
			func() -> void: press(id), func() -> void: delete_arena(id))
		_grid.add_child(card["panel"] as Control)
		cards[id] = card
		_refresh_card(id)
		if is_arena:
			arena_library.fetch_thumb(e)
		else:
			library.fetch_thumb(e)


func press(id: String) -> void:
	var e: Dictionary = _active_entry(id)
	if e.is_empty():
		return
	if _active_busy_id() == id:
		if active_tab == TAB_ARENAS:
			arena_library.cancel()
		else:
			library.cancel()
		return
	var st: String = _active_status(e)
	var ok: bool = false
	if st == VehicleLibrary.STATUS_DOWNLOAD or st == VehicleLibrary.STATUS_UPDATE:
		ok = arena_library.install(e) if active_tab == TAB_ARENAS else library.install(e)
	if ok:
		for rid: String in cards.keys():
			_refresh_card(rid)
		_status.text = tr("LIB_DOWNLOADING") % e.get("name", id)


func delete_arena(id: String) -> void:
	if active_tab != TAB_ARENAS or arena_library.busy_id == id:
		return
	if arena_library.uninstall(id):
		_refresh_card(id)
		_status.text = tr("LIB_DELETED_OK") % str(arena_library.entry(id).get("name", id))


func _wire_library(lib: Node, tab: String) -> void:
	lib.connect("catalog_loaded", func(err: String) -> void:
		if active_tab == tab:
			show_catalog(err))
	lib.connect("install_progress", func(id: String, f: float) -> void:
		if active_tab == tab and cards.has(id):
			((cards[id] as Dictionary)["bar"] as ProgressBar).value = f)
	lib.connect("install_finished", func(id: String, p: PackedStringArray) -> void:
		if active_tab == tab:
			_on_finished(id, p))
	lib.connect("thumb_loaded", func(id: String, t: Texture2D) -> void:
		if active_tab == tab and cards.has(id):
			((cards[id] as Dictionary)["thumb"] as TextureRect).texture = t)


func _refresh_tab_header() -> void:
	_title.text = tr("LIB_ARENA_TITLE" if active_tab == TAB_ARENAS else "LIB_TITLE")
	LibraryCardBuilder.style_tabs(_veh_tab_btn, _arena_tab_btn, active_tab == TAB_ARENAS)


func _fit_columns() -> void:
	_grid.columns = maxi(1, floori((_scroll.size.x + GRID_SEPARATION) / (LibraryCardBuilder.CARD_WIDTH + GRID_SEPARATION)))


func _refresh_card(id: String) -> void:
	var row: Dictionary = cards.get(id, {})
	if row.is_empty():
		return
	var st: String = _active_status(_active_entry(id))
	var btn: Button = row["button"] as Button
	var busy: bool = _active_busy_id() == id
	btn.text = tr("LIB_CANCEL") if busy else tr(str(BUTTON_KEYS[st]))
	btn.disabled = not busy and (st == VehicleLibrary.STATUS_INSTALLED or st == VehicleLibrary.STATUS_UNSUPPORTED)
	var del_btn: Button = row.get("delete", null) as Button
	if del_btn != null:
		del_btn.visible = not busy and (st == ArenaLibrary.STATUS_INSTALLED or st == ArenaLibrary.STATUS_UPDATE)
	(row["bar"] as ProgressBar).modulate.a = 1.0 if busy else 0.0


func _active_entry(id: String) -> Dictionary:
	return arena_library.entry(id) if active_tab == TAB_ARENAS else library.entry(id)


func _active_status(e: Dictionary) -> String:
	return arena_library.status(e) if active_tab == TAB_ARENAS else library.status(e)


func _active_busy_id() -> String:
	return arena_library.busy_id if active_tab == TAB_ARENAS else library.busy_id


func _on_finished(id: String, problems: PackedStringArray) -> void:
	for rid: String in cards.keys():
		_refresh_card(rid)
	var pack_name: String = str(_active_entry(id).get("name", id))
	_status.text = tr("LIB_INSTALLED_OK") % pack_name if problems.is_empty() \
		else tr("LIB_FAILED") % [pack_name, problems[0]]
	if not problems.is_empty():
		FlightLog.note(FlightRecorder.Category.ERR, "[ui:vehicle_library] %s: %s" % [id, "; ".join(problems)])


func _close() -> void:
	library.cancel()
	arena_library.cancel()
	closed.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree():
		if server_dialog != null and server_dialog.qr_dialog.visible:
			server_dialog.qr_dialog.close()
		elif server_dialog != null and server_dialog.visible:
			server_dialog.cancel()
		else:
			_close()
