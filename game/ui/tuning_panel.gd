## `ui:tuning_panel` — autoload `TuningPanel` (docs/tuning-panel.md, ADR 0009): schema-generated
## `TUNE` drawer. One tab per schema category (`net` only in debug builds), one `tuning_row.tscn`
## per key (slider or toggle, `-`/`+` steps, value, amber `*` when modified, `↺` reset), live via
## `Tuning`. `COPY DIFF JSON` / `PASTE JSON` (`car_wars_tuning_patch` envelope or a bare key map,
## all-or-nothing), `RESET TAB`, `RESET ALL`, and the Solo sandbox bar fed by
## `Tuning.register_sandbox_action` (hidden in a 2P session; `sim` rows read-only there).
## Opened from the `DBG` `TUNE` pill, `F4` (`toggle_tune`) and the sandbox Pause.
## Public: `REF_ID`, `toggle()`, `open()`, `close()`, `handle_input(event)`, `show_tab(category)`,
## `current_tab`, `row_count() -> int`, `row(key) -> Control`, `copy_diff_json() -> String`,
## `paste_json(text) -> PackedStringArray`, `press_sandbox(id) -> bool`.
extends CanvasLayer

const REF_ID: String = "ui:tuning_panel"
const ROW_SCENE: String = "res://ui/tuning_row.tscn"
const PATCH_MARKER: String = "car_wars_tuning_patch"
const PATCH_VERSION: int = 1
const DEBUG_ONLY_CATEGORIES: PackedStringArray = ["net"]
## Sandbox bar order (docs/tuning-panel.md §2) -> label key used while unregistered (disabled).
const SANDBOX_SLOTS: Dictionary = {
	"refill_boost": "TUNE_ACT_REFILL_BOOST", "cycle_weapon": "TUNE_ACT_CYCLE_WEAPON",
	"refill_special": "TUNE_ACT_REFILL_SPECIAL", "dummy_mode": "TUNE_ACT_DUMMY",
	"toggle_bot": "TUNE_ACT_TOGGLE_BOT",
}
const TAB_HEIGHT: float = 72.0
const BUTTON_FONT: int = 26
## Tab order of docs/tuning-panel.md §2; categories not listed follow alphabetically.
const CATEGORY_ORDER: PackedStringArray = ["controls", "driving", "vehicles", "weapons", "slowmo",
	"camera", "vfx", "haptics", "bot", "net", "audio", "match", "train"]
const DISPLAY_DECIMALS: int = 4
## Tab label keys: `TUNE_TAB_<CATEGORY>` in strings.csv (one per schema category).
const TAB_KEY_PREFIX: String = "TUNE_TAB_"

@export var tab_group: ButtonGroup

var current_tab: String = ""
var _rows: Dictionary = {}
var _pages: Dictionary = {}

@onready var _tabs: HFlowContainer = $Safe/Drawer/Box/Tabs
@onready var _pages_box: VBoxContainer = $Safe/Drawer/Box/Scroll/Pages
@onready var _status: Label = $Safe/Drawer/Box/Status
@onready var _bar: PanelContainer = $Safe/Drawer/Box/SandboxBar
@onready var _bar_buttons: HFlowContainer = $Safe/Drawer/Box/SandboxBar/Buttons
@onready var _title: Label = $Safe/Drawer/Box/Header/Title
@onready var _close: Button = $Safe/Drawer/Box/Header/Close
@onready var _copy: Button = $Safe/Drawer/Box/Actions/CopyDiff
@onready var _paste: Button = $Safe/Drawer/Box/Actions/Paste
@onready var _reset_tab: Button = $Safe/Drawer/Box/Actions/ResetTab
@onready var _reset_all: Button = $Safe/Drawer/Box/Actions/ResetAll


func _ready() -> void:
	_title.text = tr("TUNE_TITLE")
	_copy.text = tr("TUNE_COPY_DIFF")
	_paste.text = tr("TUNE_PASTE")
	_reset_tab.text = tr("TUNE_RESET_TAB")
	_reset_all.text = tr("TUNE_RESET_ALL")
	_close.pressed.connect(close)
	_copy.pressed.connect(func() -> void: copy_diff_json())
	_paste.pressed.connect(_on_paste_pressed)
	_reset_tab.pressed.connect(func() -> void: Tuning.reset_tab(current_tab))
	_reset_all.pressed.connect(func() -> void: Tuning.reset_all())
	_build()
	Tuning.tuning_changed.connect(func(key: String, _v: Variant) -> void: _refresh_row(key))
	Tuning.sandbox_actions_changed.connect(_build_sandbox_bar)
	_build_sandbox_bar()


func _input(event: InputEvent) -> void:
	handle_input(event)


func handle_input(event: InputEvent) -> void:
	if not event.is_echo() and event.is_action_pressed(&"toggle_tune"):
		toggle()


func toggle() -> void:
	if visible:
		close()
	else:
		open()


func open() -> void:
	visible = true
	_status.text = ""
	var in_2p: bool = Tuning.config.in_session()
	_bar.visible = not in_2p
	for key: String in _rows:
		_refresh_row(key)


func close() -> void:
	visible = false


func show_tab(category: String) -> void:
	if not _pages.has(category):
		return
	current_tab = category
	for cat: String in _pages:
		(_pages[cat] as Control).visible = cat == category
	for button: Node in _tabs.get_children():
		(button as Button).set_pressed_no_signal(button.name == category)


func row_count() -> int:
	return _rows.size()


func row(key: String) -> Control:
	return _rows.get(key)


## `COPY DIFF JSON`: changed keys only, in the `car_wars_tuning_patch` envelope.
func copy_diff_json() -> String:
	var changes: Variant = JSON.parse_string(Tuning.export_diff_json())
	var patch: Dictionary = {PATCH_MARKER: PATCH_VERSION,
		"app_version": str(ProjectSettings.get_setting("application/config/version", "dev")),
		"sim_schema_hash": Tuning.config.sim_schema_hash(),
		"sim_defaults_hash": Tuning.config.sim_defaults_hash(),
		"changes": changes if changes is Dictionary else {}}
	var text: String = JSON.stringify(patch, "  ", true, true)
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		DisplayServer.clipboard_set(text)
	_status.text = tr("TUNE_COPIED") % (patch["changes"] as Dictionary).size()
	return text


## `PASTE JSON`: envelope (`changes`) or bare map; all-or-nothing. Returns the problems.
func paste_json(text: String) -> PackedStringArray:
	var json: JSON = JSON.new()
	var problems: PackedStringArray = PackedStringArray()
	if json.parse(text) != OK or not json.data is Dictionary:
		problems.append("patch: not a JSON object")
	else:
		var data: Dictionary = json.data
		if data.has(PATCH_MARKER):
			var changes: Variant = data.get("changes")
			data = changes if changes is Dictionary else {}
		problems = Tuning.import_patch_json(JSON.stringify(data, "", true, true))
	_status.text = tr("TUNE_PASTED") if problems.is_empty() \
		else tr("TUNE_PASTE_REJECTED") % "; ".join(problems)
	return problems


func press_sandbox(id: String) -> bool:
	var actions: Dictionary = Tuning.sandbox_actions()
	if not actions.has(id) or Tuning.config.in_session():
		return false
	(actions[id]["callable"] as Callable).call()
	return true


func _on_paste_pressed() -> void:
	var text: String = ""
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		text = DisplayServer.clipboard_get()
	paste_json(text)


func _build() -> void:
	var row_scene: PackedScene = load(ROW_SCENE)
	var categories: Array[String] = []
	for key: String in Tuning.config.schema.keys():
		var category: String = Tuning.config.schema.category_of(key)
		if not categories.has(category) and (OS.is_debug_build() or not DEBUG_ONLY_CATEGORIES.has(category)):
			categories.append(category)
	categories.sort_custom(_category_before)
	for category: String in categories:
		_add_page(category)
	for key: String in Tuning.config.schema.keys():
		var category: String = Tuning.config.schema.category_of(key)
		if not _pages.has(category):
			continue
		var r: Control = row_scene.instantiate()
		r.name = key.replace(".", "_")
		(_pages[category] as VBoxContainer).add_child(r)
		_setup_row(r, key)
		_rows[key] = r
	if not _pages.is_empty():
		show_tab(_pages.keys()[0])


func _category_before(a: String, b: String) -> bool:
	var ia: int = CATEGORY_ORDER.find(a)
	var ib: int = CATEGORY_ORDER.find(b)
	if ia < 0 and ib < 0:
		return a < b
	return ib < 0 or (ia >= 0 and ia < ib)


func _add_page(category: String) -> void:
	var page: VBoxContainer = VBoxContainer.new()
	page.name = category
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pages_box.add_child(page)
	_pages[category] = page
	var tab: Button = Button.new()
	tab.name = category
	tab.toggle_mode = true
	tab.button_group = tab_group
	tab.custom_minimum_size = Vector2(0.0, TAB_HEIGHT)
	tab.add_theme_font_size_override(&"font_size", BUTTON_FONT)
	tab.text = tr(TAB_KEY_PREFIX + category.to_upper())
	tab.pressed.connect(func() -> void: show_tab(category))
	_tabs.add_child(tab)


func _setup_row(r: Control, key: String) -> void:
	var entry: Dictionary = Tuning.config.schema.entry(key)
	var is_bool: bool = str(entry["type"]) == "bool"
	var label: String = str(entry["label_pl"] if TranslationServer.get_locale().begins_with("pl")
		else entry["label_en"])
	var unit: String = str(entry.get("unit", ""))
	(r.get_node("Name") as Label).text = label if unit == "" else "%s (%s)" % [label, unit]
	var slider: HSlider = r.get_node("Slider")
	var toggle_button: CheckButton = r.get_node("Toggle")
	slider.visible = not is_bool
	toggle_button.visible = is_bool
	(r.get_node("Minus") as Control).visible = not is_bool
	(r.get_node("Plus") as Control).visible = not is_bool
	if not is_bool:
		slider.min_value = float(entry["min"])
		slider.max_value = float(entry["max"])
		slider.step = float(entry["step"])
		slider.value_changed.connect(func(v: float) -> void: Tuning.set_value(key, v))
		(r.get_node("Minus") as Button).pressed.connect(func() -> void: _step(key, -1.0))
		(r.get_node("Plus") as Button).pressed.connect(func() -> void: _step(key, 1.0))
	toggle_button.toggled.connect(func(on: bool) -> void: Tuning.set_value(key, on))
	(r.get_node("Reset") as Button).pressed.connect(func() -> void:
		Tuning.set_value(key, Tuning.config.default_value(key)))
	_refresh_row(key, r)


func _step(key: String, direction: float) -> void:
	var step: float = float(Tuning.config.schema.entry(key)["step"])
	Tuning.set_value(key, float(Tuning.get_value(key)) + direction * step)


func _refresh_row(key: String, r: Control = null) -> void:
	if r == null:
		r = _rows.get(key)
	if r == null:
		return
	var value: Variant = Tuning.get_value(key)
	var modified: bool = value != Tuning.config.default_value(key)
	var read_only: bool = Tuning.config.is_read_only(key)
	(r.get_node("Slider") as HSlider).set_value_no_signal(float(value) if not value is bool else 0.0)
	(r.get_node("Toggle") as CheckButton).set_pressed_no_signal(value is bool and value)
	(r.get_node("Value") as Label).text = _display(value)
	(r.get_node("Modified") as CanvasItem).modulate.a = 1.0 if modified else 0.0
	(r.get_node("Reset") as Button).disabled = not modified or read_only
	for part: String in ["Slider", "Toggle", "Minus", "Plus"]:
		var c: Control = r.get_node(part)
		if c is BaseButton:
			(c as BaseButton).disabled = read_only
		elif c is Range:
			(c as Range).editable = not read_only


func _display(value: Variant) -> String:
	if value is float:
		var text: String = String.num(value, DISPLAY_DECIMALS)
		return text.rstrip("0").rstrip(".") if text.contains(".") else text
	return str(value)


func _build_sandbox_bar() -> void:
	if _bar_buttons == null:
		return
	for child: Node in _bar_buttons.get_children():
		_bar_buttons.remove_child(child)  # free the name before rebuilding
		child.queue_free()
	var actions: Dictionary = Tuning.sandbox_actions()
	var ids: Array = SANDBOX_SLOTS.keys()
	for id: Variant in actions:
		if not ids.has(id):
			ids.append(id)
	for id: Variant in ids:
		var button: Button = Button.new()
		button.name = str(id)
		button.custom_minimum_size = Vector2(0.0, TAB_HEIGHT)
		button.add_theme_font_size_override(&"font_size", BUTTON_FONT)
		var registered: bool = actions.has(id)
		button.text = tr(str(actions[id]["label_key"]) if registered else str(SANDBOX_SLOTS[id]))
		button.disabled = not registered
		button.pressed.connect(func() -> void: press_sandbox(str(id)))
		_bar_buttons.add_child(button)
