## Full-screen Vehicle/Arena Library server settings panel (T-027d): the player types the catalog
## URL and an optional API key (masked, SHOW toggles it), or shares / scans a full-screen QR code
## (`LibraryQrDialog` + `AndroidBridge`) so a second phone gets all server details without typing a
## long key. SAVE stores them via `LibraryServer` and emits `saved`. Empty URL falls back to built-in.
## Public: signal `saved`, `url_edit`, `key_edit`, `share_qr_btn`, `scan_qr_btn`, `qr_dialog`,
## `open()`, `submit() -> bool`, `open_share_qr() -> bool`, `start_scan_qr() -> bool`,
## `apply_qr_payload(payload) -> bool`.
class_name LibraryServerDialog
extends Control

signal saved

var url_edit: LineEdit
var key_edit: LineEdit
var share_qr_btn: Button
var scan_qr_btn: Button
var qr_dialog: LibraryQrDialog

var _title: Label
var _back_btn: Button
var _save_btn: Button
var _addr_label: Label
var _key_label: Label
var _show_btn: CheckButton
var _error: Label
var _awaiting_scan: bool = false


func _init() -> void:
	name = "LibraryServerDialog"
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.11, 0.07, 0.06, 1.0)
	add_child(bg)
	var safe: MarginContainer = MarginContainer.new()
	safe.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["margin_left", "margin_right"]:
		safe.add_theme_constant_override(side, 64)
	for side: String in ["margin_top", "margin_bottom"]:
		safe.add_theme_constant_override(side, 24)
	add_child(safe)
	var root: VBoxContainer = VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	safe.add_child(root)
	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	root.add_child(header)
	_back_btn = _header_btn(cancel)
	header.add_child(_back_btn)
	_title = Label.new()
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 34)
	_title.add_theme_color_override("font_color", Color(1.0, 0.84, 0.34))
	header.add_child(_title)
	_save_btn = _header_btn(submit)
	header.add_child(_save_btn)
	var form: VBoxContainer = VBoxContainer.new()
	form.add_theme_constant_override("separation", 10)
	root.add_child(form)
	_addr_label = _label()
	form.add_child(_addr_label)
	url_edit = _edit("192.168.0.10:8765")
	url_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_URL
	form.add_child(url_edit)
	_key_label = _label()
	form.add_child(_key_label)
	var key_row: HBoxContainer = HBoxContainer.new()
	key_row.add_theme_constant_override("separation", 12)
	form.add_child(key_row)
	key_edit = _edit("")
	key_edit.secret = true
	key_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	key_row.add_child(key_edit)
	_show_btn = CheckButton.new()
	_show_btn.add_theme_font_size_override("font_size", 20)
	_show_btn.toggled.connect(func(on: bool) -> void: key_edit.secret = not on)
	key_row.add_child(_show_btn)
	var qr_row: HBoxContainer = HBoxContainer.new()
	qr_row.add_theme_constant_override("separation", 16)
	form.add_child(qr_row)
	share_qr_btn = _action_btn(open_share_qr)
	qr_row.add_child(share_qr_btn)
	scan_qr_btn = _action_btn(start_scan_qr)
	qr_row.add_child(scan_qr_btn)
	_error = _label()
	_error.add_theme_color_override("font_color", Color(1.0, 0.45, 0.35))
	form.add_child(_error)
	qr_dialog = LibraryQrDialog.new()
	add_child(qr_dialog)


func _ready() -> void:
	AndroidBridge.qr_scanned.connect(_on_qr_scanned)
	AndroidBridge.qr_scan_cancelled.connect(_on_qr_cancelled)
	AndroidBridge.qr_scan_error.connect(_on_qr_error)


func _exit_tree() -> void:
	_stop_scan()
	if AndroidBridge.qr_scanned.is_connected(_on_qr_scanned):
		AndroidBridge.qr_scanned.disconnect(_on_qr_scanned)
	if AndroidBridge.qr_scan_cancelled.is_connected(_on_qr_cancelled):
		AndroidBridge.qr_scan_cancelled.disconnect(_on_qr_cancelled)
	if AndroidBridge.qr_scan_error.is_connected(_on_qr_error):
		AndroidBridge.qr_scan_error.disconnect(_on_qr_error)


func open() -> void:
	_title.text = tr("LIB_SERVER_TITLE")
	_back_btn.text = tr("SETTINGS_BACK")
	_save_btn.text = tr("LIB_SERVER_SAVE")
	_addr_label.text = tr("LIB_SERVER_ADDRESS")
	_key_label.text = tr("LIB_SERVER_KEY")
	_show_btn.text = tr("LIB_SERVER_SHOW")
	share_qr_btn.text = tr("LIB_SERVER_SHARE_QR")
	scan_qr_btn.text = tr("LIB_SERVER_SCAN_QR")
	url_edit.text = LibraryServer.url()
	key_edit.text = LibraryServer.api_key()
	_error.text = ""
	scan_qr_btn.visible = AndroidBridge.has_qr_scanner()
	qr_dialog.close()
	show()
	move_to_front()


func submit() -> bool:
	var raw_url: String = url_edit.text.strip_edges()
	if raw_url.to_lower().begins_with(LibraryServerShare.SCHEME_PREFIX):
		return apply_qr_payload(raw_url)
	if not LibraryServer.save(url_edit.text, key_edit.text):
		_error.text = tr("LIB_SERVER_BAD_URL")
		return false
	_stop_scan()
	qr_dialog.close()
	hide()
	saved.emit()
	return true


func open_share_qr() -> bool:
	var target_url: String = url_edit.text.strip_edges()
	if target_url.is_empty():
		target_url = LibraryServerShare.active_url()
	if target_url.is_empty():
		_error.text = tr("LIB_QR_NO_SERVER")
		return false
	var norm: String = LibraryServer.normalize(target_url)
	if not LibraryServer.valid_url(norm):
		_error.text = tr("LIB_SERVER_BAD_URL")
		return false
	if not qr_dialog.open_for(norm, key_edit.text):
		_error.text = tr("LIB_QR_TOO_LONG")
		return false
	_error.text = ""
	return true


func start_scan_qr() -> bool:
	_error.text = ""
	if not AndroidBridge.has_qr_scanner():
		_error.text = tr("LIB_QR_SCAN_FAILED")
		return false
	_awaiting_scan = true
	if not AndroidBridge.start_qr_scan():
		_awaiting_scan = false
		_error.text = tr("LIB_QR_SCAN_FAILED")
		return false
	return true


func apply_qr_payload(payload: String) -> bool:
	var decoded: Dictionary = LibraryServerShare.decode(payload)
	if not bool(decoded.get("ok", false)):
		_error.text = tr(str(decoded.get("error", "LIB_QR_INVALID")))
		return false
	url_edit.text = str(decoded["url"])
	key_edit.text = str(decoded["api_key"])
	return submit()


func cancel() -> void:
	_stop_scan()
	qr_dialog.close()
	hide()


func _on_qr_scanned(text: String) -> void:
	if not _awaiting_scan:
		return
	_awaiting_scan = false
	apply_qr_payload(text)


func _on_qr_cancelled() -> void:
	_awaiting_scan = false


func _on_qr_error(reason: String) -> void:
	if not _awaiting_scan:
		return
	_awaiting_scan = false
	_error.text = tr("LIB_QR_CAM_DENIED" if reason == "denied" else "LIB_QR_SCAN_FAILED")


func _stop_scan() -> void:
	if _awaiting_scan:
		_awaiting_scan = false
		AndroidBridge.cancel_qr_scan()


func _label() -> Label:
	var lbl: Label = Label.new()
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 22)
	return lbl


func _edit(hint: String) -> LineEdit:
	var edit: LineEdit = LineEdit.new()
	edit.placeholder_text = hint
	edit.custom_minimum_size = Vector2(0, 58)
	edit.add_theme_font_size_override("font_size", 22)
	return edit


func _header_btn(cb: Callable) -> Button:
	var btn: Button = Button.new()
	btn.custom_minimum_size = Vector2(160, 62)
	btn.add_theme_font_size_override("font_size", 22)
	btn.pressed.connect(cb)
	return btn


func _action_btn(cb: Callable) -> Button:
	var btn: Button = Button.new()
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 60)
	btn.add_theme_font_size_override("font_size", 22)
	btn.pressed.connect(cb)
	return btn
