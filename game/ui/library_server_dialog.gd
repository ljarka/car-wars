## Vehicle Library server dialog (T-027d): the player types the catalog URL and an optional API
## key (masked, SHOW toggles it), or shares / scans a QR code (`LibraryQrDialog` + `AndroidBridge`)
## so a second phone gets all server details without typing a long key. SAVE stores them via
## `LibraryServer` and emits `saved`. Empty URL falls back to the built-in one.
## Public: signal `saved`, `url_edit`, `key_edit`, `share_qr_btn`, `scan_qr_btn`, `qr_dialog`,
## `open()`, `submit() -> bool`, `open_share_qr() -> bool`, `start_scan_qr() -> bool`,
## `apply_qr_payload(payload) -> bool`.
class_name LibraryServerDialog
extends ConfirmationDialog

signal saved

const TOP_MARGIN: int = 24  # pinned near the top: the phone's on-screen keyboard covers the bottom half

var url_edit: LineEdit
var key_edit: LineEdit
var share_qr_btn: Button
var scan_qr_btn: Button
var qr_dialog: LibraryQrDialog

var _error: Label
var _awaiting_scan: bool = false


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
	box.add_child(_label("LIB_SERVER_ADDRESS"))
	url_edit = _edit("192.168.0.10:8765")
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
	var qr_row: HBoxContainer = HBoxContainer.new()
	qr_row.add_theme_constant_override("separation", 12)
	box.add_child(qr_row)
	share_qr_btn = _action_btn("LIB_SERVER_SHARE_QR", open_share_qr)
	qr_row.add_child(share_qr_btn)
	scan_qr_btn = _action_btn("LIB_SERVER_SCAN_QR", start_scan_qr)
	qr_row.add_child(scan_qr_btn)
	_error = _label("")
	_error.add_theme_color_override("font_color", Color(1.0, 0.45, 0.35))
	box.add_child(_error)
	qr_dialog = LibraryQrDialog.new()
	add_child(qr_dialog)
	confirmed.connect(submit)
	canceled.connect(_stop_scan)
	close_requested.connect(_stop_scan)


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
	url_edit.text = LibraryServer.url()
	key_edit.text = LibraryServer.api_key()
	_error.text = ""
	scan_qr_btn.visible = AndroidBridge.has_qr_scanner()
	popup_centered()
	position.y = TOP_MARGIN + get_theme_constant("title_height", "Window")


func submit() -> bool:
	var raw_url: String = url_edit.text.strip_edges()
	if raw_url.to_lower().begins_with(LibraryServerShare.SCHEME_PREFIX):
		return apply_qr_payload(raw_url)
	if not LibraryServer.save(url_edit.text, key_edit.text):
		_error.text = tr("LIB_SERVER_BAD_URL")
		return false
	_stop_scan()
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


func _action_btn(key: String, cb: Callable) -> Button:
	var btn: Button = Button.new()
	btn.text = key
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 50)
	btn.add_theme_font_size_override("font_size", 20)
	btn.pressed.connect(cb)
	return btn
