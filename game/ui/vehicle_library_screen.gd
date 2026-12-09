## Vehicle Library (`ui:vehicle_library`, T-027b, ADR 0023): the owner's curated catalog of
## downloadable vehicle packs, opened from the Garage on top of it. A grid of cards (T-027e; the
## column count follows the width), one per pack: the server's picture of the real model (a neutral
## placeholder until it arrives, never the base car), name, base car, handling summary (HP · top
## speed · mass from the pack physics), and an action
## button `DOWNLOAD` / `INSTALLED` / `UPDATE` / `UPDATE THE GAME`, with a progress bar + cancel
## while downloading. Errors (offline, no catalog URL, failed install) show in the status line.
## Header SERVER button (T-027d) opens `LibraryServerDialog` (catalog URL + API key); SAVE
## re-fetches the catalog.
## Public: `REF_ID`, signal `closed`, `library` (`VehicleLibrary`), `cards` (id -> card dict:
## panel, thumb, button, bar),
## `server_dialog`, `status_text()`, `show_catalog(error)` (re-renders from `library.entries`),
## `press(id)`, `reload()`.
class_name VehicleLibraryScreen
extends Control

const REF_ID: String = "ui:vehicle_library"
const CARD_WIDTH: float = 352.0
const THUMB_SIZE: Vector2 = Vector2(320, 200)
const GRID_SEPARATION: float = 16.0
const PLACEHOLDER_COLOR: Color = Color(0.07, 0.045, 0.04, 1.0)
const BUTTON_KEYS: Dictionary = {
	VehicleLibrary.STATUS_DOWNLOAD: "LIB_DOWNLOAD", VehicleLibrary.STATUS_INSTALLED: "LIB_INSTALLED",
	VehicleLibrary.STATUS_UPDATE: "LIB_UPDATE", VehicleLibrary.STATUS_UNSUPPORTED: "LIB_UNSUPPORTED",
}

signal closed

var library: VehicleLibrary = null
var cards: Dictionary = {}
var server_dialog: LibraryServerDialog = null

@onready var _back_btn: Button = $Safe/VBox/Header/BackBtn
@onready var _server_btn: Button = $Safe/VBox/Header/ServerBtn
@onready var _title: Label = $Safe/VBox/Header/Title
@onready var _status: Label = $Safe/VBox/Status
@onready var _scroll: ScrollContainer = $Safe/VBox/Scroll
@onready var _grid: GridContainer = $Safe/VBox/Scroll/Grid


func _ready() -> void:
	library = VehicleLibrary.new()
	add_child(library)
	library.catalog_loaded.connect(show_catalog)
	library.install_progress.connect(_on_progress)
	library.install_finished.connect(_on_finished)
	library.thumb_loaded.connect(_on_thumb)
	_back_btn.pressed.connect(_close)
	_scroll.resized.connect(_fit_columns)
	_title.text = tr("LIB_TITLE")
	_back_btn.text = tr("SETTINGS_BACK")
	_server_btn.text = tr("LIB_SERVER")
	server_dialog = LibraryServerDialog.new()
	add_child(server_dialog)
	server_dialog.saved.connect(reload)
	_server_btn.pressed.connect(server_dialog.open)
	reload()


func reload() -> void:
	library.cancel()
	_status.text = tr("LIB_LOADING")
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
	_status.text = tr("LIB_EMPTY") if library.entries.is_empty() else tr("LIB_HINT")
	for e: Dictionary in library.entries:
		_add_card(e)
		library.fetch_thumb(e)


## The row's action: download / update (install), cancel while busy; no-op otherwise.
func press(id: String) -> void:
	var e: Dictionary = library.entry(id)
	if e.is_empty():
		return
	if library.busy_id == id:
		library.cancel()
		return
	var st: String = library.status(e)
	if (st == VehicleLibrary.STATUS_DOWNLOAD or st == VehicleLibrary.STATUS_UPDATE) and library.install(e):
		_set_busy(id, true)


func _add_card(e: Dictionary) -> void:
	var id: String = str(e["id"])
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "Card_" + id
	panel.custom_minimum_size = Vector2(CARD_WIDTH, 0)
	panel.add_theme_stylebox_override("panel", GarageCarousel.card_style(false))
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	var thumb_bg: PanelContainer = PanelContainer.new()
	var bg_style: StyleBoxFlat = StyleBoxFlat.new()
	bg_style.bg_color = PLACEHOLDER_COLOR
	bg_style.set_corner_radius_all(6)
	thumb_bg.add_theme_stylebox_override("panel", bg_style)
	box.add_child(thumb_bg)
	var thumb: TextureRect = TextureRect.new()
	thumb.name = "Thumb"
	thumb.custom_minimum_size = THUMB_SIZE
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	thumb_bg.add_child(thumb)  # empty (placeholder) until the server's picture arrives
	box.add_child(_label(str(e["name"]).to_upper(), 26, Color(1.0, 0.84, 0.34)))
	box.add_child(_label(tr("LIB_BASE") % tr(VehicleRegistry.name_key(str(e["base"]))), 19,
		Color(0.95, 0.86, 0.78, 0.92)))
	box.add_child(_label(_summary(e["physics"] as Dictionary), 19, Color(0.95, 0.86, 0.78, 0.92)))
	var btn: Button = Button.new()
	btn.custom_minimum_size = Vector2(0, 62)
	btn.add_theme_font_size_override("font_size", 22)
	btn.pressed.connect(func() -> void: press(id))
	box.add_child(btn)
	var bar: ProgressBar = ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 14)
	bar.max_value = 1.0
	bar.show_percentage = false
	bar.modulate.a = 0.0  # keeps its space so cards do not jump while downloading
	box.add_child(bar)
	_grid.add_child(panel)
	cards[id] = {"panel": panel, "thumb": thumb, "button": btn, "bar": bar}
	_refresh_card(id)


func _fit_columns() -> void:
	_grid.columns = maxi(1, floori((_scroll.size.x + GRID_SEPARATION) / (CARD_WIDTH + GRID_SEPARATION)))


func _refresh_card(id: String) -> void:
	var row: Dictionary = cards.get(id, {})
	if row.is_empty():
		return
	var st: String = library.status(library.entry(id))
	var btn: Button = row["button"] as Button
	var busy: bool = library.busy_id == id
	btn.text = tr("LIB_CANCEL") if busy else tr(str(BUTTON_KEYS[st]))
	btn.disabled = not busy and (st == VehicleLibrary.STATUS_INSTALLED or st == VehicleLibrary.STATUS_UNSUPPORTED)
	(row["bar"] as ProgressBar).modulate.a = 1.0 if busy else 0.0


func _set_busy(id: String, _on: bool) -> void:
	for rid: String in cards.keys():
		_refresh_card(rid)
	_status.text = tr("LIB_DOWNLOADING") % library.entry(id).get("name", id)


func _summary(physics: Dictionary) -> String:
	if physics.is_empty():
		return ""
	return tr("LIB_STATS") % [int(physics.get("max_hp", 0)), float(physics.get("max_speed", 0.0)),
		float(physics.get("mass_kg", 0.0))]


func _label(text: String, font_size: int, color: Color) -> Label:
	var lbl: Label = Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return lbl


func _on_progress(id: String, fraction: float) -> void:
	if cards.has(id):
		((cards[id] as Dictionary)["bar"] as ProgressBar).value = fraction


func _on_finished(id: String, problems: PackedStringArray) -> void:
	for rid: String in cards.keys():
		_refresh_card(rid)
	var pack_name: String = str(library.entry(id).get("name", id))
	_status.text = tr("LIB_INSTALLED_OK") % pack_name if problems.is_empty() \
		else tr("LIB_FAILED") % [pack_name, problems[0]]
	if not problems.is_empty():
		FlightLog.note(FlightRecorder.Category.ERR, "[ui:vehicle_library] %s: %s" % [id, "; ".join(problems)])


func _on_thumb(id: String, texture: Texture2D) -> void:
	if cards.has(id):
		((cards[id] as Dictionary)["thumb"] as TextureRect).texture = texture


func _close() -> void:
	library.cancel()
	closed.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree():
		_close()
