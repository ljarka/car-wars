## Full-screen QR share overlay for Vehicle/Arena Library server settings: fills the whole screen
## so the QR code renders at ~88% of viewport height (easy to scan from comfortable camera focus
## distance on both Android and iPhone) alongside server URL, key indicator, COPY LINK, and CLOSE.
## Public: `payload`, `qr_rect`, `copy_btn`, `open_for(server_url, api_key) -> bool`, `close()`.
class_name LibraryQrDialog
extends Control

const QR_MODULE_PX: int = 10
const MARGIN_Y: int = 32
const MARGIN_X: int = 56

var payload: String = ""
var qr_rect: TextureRect
var copy_btn: Button

var _qr_frame: ColorRect
var _title_label: Label
var _url_label: Label
var _key_label: Label
var _hint_label: Label
var _close_btn: Button


func _init() -> void:
	name = "LibraryQrDialog"
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.09, 0.06, 0.05, 1.0)
	add_child(bg)
	var safe: MarginContainer = MarginContainer.new()
	safe.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["margin_left", "margin_right"]:
		safe.add_theme_constant_override(side, MARGIN_X)
	for side: String in ["margin_top", "margin_bottom"]:
		safe.add_theme_constant_override(side, MARGIN_Y)
	add_child(safe)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 44)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	safe.add_child(row)
	_qr_frame = ColorRect.new()
	_qr_frame.color = Color.WHITE
	_qr_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_qr_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_qr_frame.custom_minimum_size = Vector2(560, 560)
	row.add_child(_qr_frame)
	qr_rect = TextureRect.new()
	qr_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	qr_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	qr_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	qr_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_qr_frame.add_child(qr_rect)
	var info: VBoxContainer = VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_theme_constant_override("separation", 18)
	row.add_child(info)
	_title_label = _label(34, Color(1.0, 0.84, 0.34))
	info.add_child(_title_label)
	_hint_label = _label(22, Color(0.95, 0.9, 0.85))
	info.add_child(_hint_label)
	_url_label = _label(20, Color(1.0, 0.84, 0.34))
	info.add_child(_url_label)
	_key_label = _label(20, Color(0.75, 0.92, 0.72))
	info.add_child(_key_label)
	copy_btn = _button(_copy_link)
	info.add_child(copy_btn)
	_close_btn = _button(close)
	info.add_child(_close_btn)
	resized.connect(_fit_qr)


func open_for(server_url: String, api_key: String) -> bool:
	var uri: String = LibraryServerShare.encode(server_url, api_key)
	if uri.is_empty():
		return false
	var img: Image = QrEncoder.to_image(uri, QR_MODULE_PX)
	if img == null:
		return false
	payload = uri
	qr_rect.texture = ImageTexture.create_from_image(img)
	_title_label.text = tr("LIB_QR_TITLE")
	_hint_label.text = tr("LIB_QR_HINT")
	_url_label.text = LibraryServer.normalize(server_url)
	_key_label.text = tr("LIB_QR_NO_KEY" if api_key.strip_edges().is_empty() else "LIB_QR_INCLUDES_KEY")
	copy_btn.text = tr("LIB_QR_COPY")
	_close_btn.text = tr("LIB_QR_CLOSE")
	show()
	move_to_front()
	_fit_qr()
	return true


func close() -> void:
	hide()


func _fit_qr() -> void:
	var avail_h: float = maxf(240.0, size.y - float(MARGIN_Y * 2))
	var avail_w: float = maxf(240.0, size.x * 0.50)
	var side: float = floorf(minf(avail_h, avail_w))
	_qr_frame.custom_minimum_size = Vector2(side, side)


func _copy_link() -> void:
	if payload.is_empty():
		return
	DisplayServer.clipboard_set(payload)
	copy_btn.text = tr("LIB_QR_COPIED")


func _label(px: int, col: Color) -> Label:
	var lbl: Label = Label.new()
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", px)
	lbl.add_theme_color_override("font_color", col)
	return lbl


func _button(cb: Callable) -> Button:
	var btn: Button = Button.new()
	btn.custom_minimum_size = Vector2(260, 60)
	btn.add_theme_font_size_override("font_size", 22)
	btn.pressed.connect(cb)
	return btn
