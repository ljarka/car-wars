## Vehicle Library server dialog (T-027d): the player types the catalog URL and an optional API
## key (masked, SHOW toggles it); SAVE stores them via `LibraryServer` and emits `saved`. An empty
## URL falls back to the built-in one. A URL that is not http(s) keeps the dialog open with an error.
## Public: signal `saved`, `url_edit`, `key_edit`, `open()`, `submit() -> bool`.
class_name LibraryServerDialog
extends ConfirmationDialog

signal saved

const TOP_MARGIN: int = 24  # pinned near the top: the phone's on-screen keyboard covers the bottom half

var url_edit: LineEdit
var key_edit: LineEdit

var _error: Label


func _init() -> void:
	name = "LibraryServerDialog"
	title = "LIB_SERVER_TITLE"
	ok_button_text = "LIB_SERVER_SAVE"
	cancel_button_text = "LIB_CANCEL"
	dialog_hide_on_ok = false
	min_size = Vector2i(760, 0)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	box.add_child(_label("LIB_SERVER_URL"))
	url_edit = _edit("https://example.com/catalog.json")
	url_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_URL
	box.add_child(url_edit)
	box.add_child(_label("LIB_SERVER_KEY"))
	var key_row: HBoxContainer = HBoxContainer.new()
	box.add_child(key_row)
	key_edit = _edit("")
	key_edit.secret = true
	key_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	key_row.add_child(key_edit)
	var show_btn: CheckButton = CheckButton.new()
	show_btn.text = "LIB_SERVER_SHOW"
	show_btn.toggled.connect(func(on: bool) -> void: key_edit.secret = not on)
	key_row.add_child(show_btn)
	_error = _label("")
	_error.add_theme_color_override("font_color", Color(1.0, 0.45, 0.35))
	box.add_child(_error)
	confirmed.connect(submit)


func open() -> void:
	url_edit.text = LibraryServer.url()
	key_edit.text = LibraryServer.api_key()
	_error.text = ""
	popup_centered()
	position.y = TOP_MARGIN + get_theme_constant("title_height", "Window")


func submit() -> bool:
	if not LibraryServer.save(url_edit.text, key_edit.text):
		_error.text = tr("LIB_SERVER_BAD_URL")
		return false
	hide()
	saved.emit()
	return true


func _label(key: String) -> Label:
	var lbl: Label = Label.new()
	lbl.text = key
	lbl.add_theme_font_size_override("font_size", 20)
	return lbl


func _edit(hint: String) -> LineEdit:
	var edit: LineEdit = LineEdit.new()
	edit.placeholder_text = hint
	edit.custom_minimum_size = Vector2(0, 56)
	edit.add_theme_font_size_override("font_size", 20)
	return edit
