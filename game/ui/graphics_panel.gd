## Graphics overlay (T-068): quality preset plus single options, opened from Settings -> Graphics;
## every tap applies and saves at once. Changing an option makes the preset "Custom", picking a
## preset clears the changes. Public: `open(profile)`, `close()`, signal `closed`, `buttons`.
class_name GraphicsPanel
extends Control

signal closed

## Row id -> [label key, hint key].
const ROWS: Dictionary = {
	"preset": ["SETTINGS_QUALITY", "GRAPHICS_PRESET_HINT"],
	"scale": ["GRAPHICS_SCALE", "GRAPHICS_SCALE_HINT"],
	"shadows": ["GRAPHICS_SHADOWS", "GRAPHICS_SHADOWS_HINT"],
	"smooth": ["GRAPHICS_SMOOTH", "GRAPHICS_SMOOTH_HINT"],
	"glow": ["GRAPHICS_GLOW", "GRAPHICS_GLOW_HINT"],
	"effects": ["GRAPHICS_EFFECTS", "GRAPHICS_EFFECTS_HINT"],
}

var profile: ProfileStore = null
var buttons: Dictionary = {}
var _margin: MarginContainer = null
var _title: Label = null
var _close_btn: Button = null
var _texts: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.02, 0.94)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_margin = MarginContainer.new()
	_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_margin)
	_apply_safe_area()
	var panel := PanelContainer.new()
	_margin.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)
	var header := HBoxContainer.new()
	vbox.add_child(header)
	_title = _label(30)
	header.add_child(_title)
	_close_btn = _button(close)
	header.add_child(_close_btn)
	for id: String in ROWS:
		vbox.add_child(_row(id))
	refresh_labels()


func open(p: ProfileStore) -> void:
	profile = p
	refresh_labels()
	visible = true


func close() -> void:
	visible = false
	closed.emit()


func refresh_labels() -> void:
	if _title == null:
		return
	_title.text = tr("GRAPHICS_TITLE")
	_close_btn.text = tr("SETTINGS_BACK")
	for id: String in ROWS:
		for i: int in 2:
			(_texts[id][i] as Label).text = tr(str(ROWS[id][i]))
	if profile == null:
		return
	var now: Dictionary = profile.graphics_values()
	(buttons["preset"] as Button).text = preset_label(profile)
	(buttons["scale"] as Button).text = "%d%%" % roundi(float(now["scale"]) * 100.0)
	for id: String in GraphicsOptions.SWITCHES:
		(buttons[id] as Button).text = tr("SETTINGS_ON") if bool(now[id]) else tr("SETTINGS_OFF")


## The preset's name, or "Custom" while single options differ from it.
static func preset_label(p: ProfileStore) -> String:
	var id: String = "CUSTOM" if not p.graphics.is_empty() else p.quality_preset.to_upper()
	return str(TranslationServer.translate("SETTINGS_QUALITY_" + id))


func _on_pressed(id: String) -> void:
	if profile == null:
		return
	var now: Dictionary = profile.graphics_values()
	if id == "preset":
		# From "Custom" the first tap goes back to the plain preset it started from.
		if profile.graphics.is_empty():
			var all: Array = ProfileStore.QUALITY_PRESETS
			profile.quality_preset = str(all[(all.find(profile.quality_preset) + 1) % all.size()])
		profile.graphics = {}
	elif id == "scale":
		profile.set_graphics("scale", GraphicsOptions.next_scale(float(now["scale"])))
	else:
		profile.set_graphics(id, not bool(now[id]))
	profile.apply_quality(Tuning.config, get_tree().root, true, Tuning.set_value)
	Tuning.save_now()
	profile.save()
	refresh_labels()


func _row(id: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override("separation", 0)
	var hint: Label = _label(18)
	hint.modulate.a = 0.65
	_texts[id] = [_label(23), hint]
	for l: Label in _texts[id]:
		texts.add_child(l)
	row.add_child(texts)
	buttons[id] = _button(_on_pressed.bind(id))
	row.add_child(buttons[id] as Button)
	return row


func _label(font_size: int) -> Label:
	var l := Label.new()
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", font_size)
	return l


func _button(cb: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(220, 60)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", 21)
	b.pressed.connect(cb)
	return b


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		refresh_labels()
	elif what == NOTIFICATION_RESIZED and is_node_ready():
		_apply_safe_area()


func _apply_safe_area() -> void:
	if _margin == null:
		return
	var vp: Vector2 = get_viewport_rect().size
	var sa: Rect2i = DisplayServer.get_display_safe_area()
	var left: int = maxi(90, sa.position.x)
	var top: int = maxi(28, sa.position.y)
	var right: int = maxi(90, int(vp.x) - sa.end.x) if sa.size.x > 0 else 90
	var bottom: int = maxi(28, int(vp.y) - sa.end.y) if sa.size.y > 0 else 28
	_margin.add_theme_constant_override("margin_left", left)
	_margin.add_theme_constant_override("margin_top", top)
	_margin.add_theme_constant_override("margin_right", right)
	_margin.add_theme_constant_override("margin_bottom", bottom)
