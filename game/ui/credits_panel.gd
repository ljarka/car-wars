## Credits overlay (T-036, ADR 0003 amendment): lists every CC BY asset with its author, source and
## license, plus the CC0 / OFL sources. Opened from Settings → Credits; Close or Back hides it.
## Public: `CreditsPanel.ENTRIES`, `credits_text()`, `open()`, `close()`.
class_name CreditsPanel
extends Control

## One row per credited third-party asset. CC BY rows are required by their license
## (must match the CC BY rows of `game/assets/LICENSE-ASSETS.md`).
const ENTRIES: Array[Dictionary] = [
	{
		"work": "Car (5 parked cars, Warsaw)",
		"author": "Elbolillo",
		"url": "https://sketchfab.com/3d-models/car-eff4277f263d44fdb4a3f4551d41b3de",
		"license": "CC BY 4.0 (modified)",
	},
	{
		"work": "High Detail Elm Tree Collection (2 elms, Warsaw)",
		"author": "Jagobo",
		"url": "https://sketchfab.com/3d-models/high-detail-elm-tree-collection-0fee36ee370244688c91ab430f87b039",
		"license": "CC BY 4.0 (modified)",
	},
	{
		"work": "1985 DeLorean DMC-12 Time Machine BTTF (vehicle library car)",
		"author": "Ddiaz Design",
		"url": "https://sketchfab.com/3d-models/1985-delorean-dmc-12-time-machine-bttf-c6d865257d344523be373f543323ae18",
		"license": "CC BY-NC-SA 4.0 (modified)",
	},
	{
		"work": "Car Kit, Racing Kit, City & audio packs",
		"author": "Kenney",
		"url": "https://kenney.nl",
		"license": "CC0 1.0",
	},
	{
		"work": "Textured Stylized Trees",
		"author": "Quaternius",
		"url": "https://quaternius.com",
		"license": "CC0 1.0",
	},
	{
		"work": "Fonts: Russo One, Rubik, Righteous",
		"author": "Jovanny Lemonad, The Rubik Project Authors, Astigmatic",
		"url": "https://github.com/google/fonts",
		"license": "SIL OFL 1.1",
	},
]

signal closed

var _title: Label = null
var _body: Label = null
var _close_btn: Button = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.02, 0.94)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 90)
	for side: String in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 40)
	add_child(margin)
	var panel := PanelContainer.new()
	margin.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	panel.add_child(vbox)
	var header := HBoxContainer.new()
	vbox.add_child(header)
	_title = Label.new()
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.add_theme_font_size_override("font_size", 30)
	header.add_child(_title)
	_close_btn = Button.new()
	_close_btn.custom_minimum_size = Vector2(180, 58)
	_close_btn.add_theme_font_size_override("font_size", 22)
	_close_btn.pressed.connect(close)
	header.add_child(_close_btn)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)
	_body = Label.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_theme_font_size_override("font_size", 20)
	scroll.add_child(_body)
	refresh_labels()


func refresh_labels() -> void:
	if _title == null:
		return
	_title.text = tr("CREDITS_TITLE")
	_close_btn.text = tr("CREDITS_CLOSE")
	_body.text = tr("CREDITS_INTRO") + "\n\n" + credits_text()


static func credits_text() -> String:
	var lines: PackedStringArray = []
	for e: Dictionary in ENTRIES:
		lines.append("%s — %s\n%s · %s" % [e["work"], e["author"], e["license"], e["url"]])
	return "\n\n".join(lines)


func open() -> void:
	refresh_labels()
	visible = true


func close() -> void:
	visible = false
	closed.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		refresh_labels()
