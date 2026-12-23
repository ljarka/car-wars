## QR share dialog for Vehicle/Arena Library server settings: displays a crisp QR code carrying
## the normalized server URL and optional API key (`carwars://library?u=...&k=...`) so another
## phone can scan it via Library -> SERVER -> SCAN QR without typing a long API key.
## Public: `payload`, `qr_rect`, `copy_btn`, `open_for(server_url, api_key) -> bool`.
class_name LibraryQrDialog
extends AcceptDialog

const QR_SIZE_PX: int = 300
const QR_MODULE_PX: int = 8

var payload: String = ""
var qr_rect: TextureRect
var copy_btn: Button

var _url_label: Label
var _key_label: Label
var _hint_label: Label


func _init() -> void:
	name = "LibraryQrDialog"
	title = "LIB_QR_TITLE"
	ok_button_text = "LIB_QR_CLOSE"
	min_size = Vector2i(720, 0)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	add_child(row)
	qr_rect = TextureRect.new()
	qr_rect.custom_minimum_size = Vector2(QR_SIZE_PX, QR_SIZE_PX)
	qr_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	qr_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	qr_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	row.add_child(qr_rect)
	var info: VBoxContainer = VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 12)
	row.add_child(info)
	_hint_label = _label(20, Color(0.95, 0.9, 0.85))
	info.add_child(_hint_label)
	_url_label = _label(18, Color(1.0, 0.84, 0.34))
	info.add_child(_url_label)
	_key_label = _label(18, Color(0.75, 0.92, 0.72))
	info.add_child(_key_label)
	copy_btn = Button.new()
	copy_btn.custom_minimum_size = Vector2(0, 52)
	copy_btn.add_theme_font_size_override("font_size", 20)
	copy_btn.pressed.connect(_copy_link)
	info.add_child(copy_btn)


func open_for(server_url: String, api_key: String) -> bool:
	var uri: String = LibraryServerShare.encode(server_url, api_key)
	if uri.is_empty():
		return false
	var img: Image = QrEncoder.to_image(uri, QR_MODULE_PX)
	if img == null:
		return false
	payload = uri
	qr_rect.texture = ImageTexture.create_from_image(img)
	_hint_label.text = tr("LIB_QR_HINT")
	_url_label.text = LibraryServer.normalize(server_url)
	_key_label.text = tr("LIB_QR_NO_KEY" if api_key.strip_edges().is_empty() else "LIB_QR_INCLUDES_KEY")
	copy_btn.text = tr("LIB_QR_COPY")
	popup_centered()
	return true


func _copy_link() -> void:
	if payload.is_empty():
		return
	DisplayServer.clipboard_set(payload)
	copy_btn.text = tr("LIB_QR_COPIED")


func _label(px: int, col: Color) -> Label:
	var lbl: Label = Label.new()
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.custom_minimum_size = Vector2(320, 0)
	lbl.add_theme_font_size_override("font_size", px)
	lbl.add_theme_color_override("font_color", col)
	return lbl
