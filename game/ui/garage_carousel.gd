## Garage bottom thumbnail carousel (split out of `garage_screen.gd`, T-027b): one card per car
## id (roster thumbnail, or a vehicle pack's own `thumb.png` / its base car's), orange border on
## the selected card, a `DOWNLOADED` badge on pack cards, and scroll-into-view.
## Public: `build(ids, on_select: Callable(id))` (rebuilds), `refresh(selected)`,
## `scroll_into_view(selected)`, `ids`, static `card_style(selected) -> StyleBoxFlat`, `straighten(btn)`.
class_name GarageCarousel
extends RefCounted

const ROSTER_DIR: String = "res://assets/generated/roster/"
const THUMB_FILE: String = "thumb.png"

var ids: PackedStringArray = PackedStringArray()

var _strip: HBoxContainer
var _scroll: ScrollContainer
var _cards: Dictionary = {}


func _init(strip: HBoxContainer, scroll: ScrollContainer) -> void:
	_strip = strip
	_scroll = scroll


func build(car_ids: PackedStringArray, on_select: Callable) -> void:
	for child: Node in _strip.get_children():
		_strip.remove_child(child)
		child.queue_free()
	_cards.clear()
	ids = car_ids
	for id: String in ids:
		var card: PanelContainer = PanelContainer.new()
		card.name = "Card_" + id.replace(".", "_")
		card.custom_minimum_size = Vector2(156, 136)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed \
					and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				on_select.call(id))
		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 4)
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var thumb: TextureRect = TextureRect.new()
		thumb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		thumb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thumb.texture = thumbnail(id)
		var name_lbl: Label = Label.new()
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.add_theme_font_size_override("font_size", 17)
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		vbox.add_child(thumb)
		vbox.add_child(name_lbl)
		card.add_child(vbox)
		if VehicleRegistry.is_pack(id):
			card.add_child(_badge())
		_strip.add_child(card)
		_cards[id] = {"panel": card, "lbl": name_lbl}


func refresh(selected: String) -> void:
	for id: String in ids:
		var entry: Dictionary = _cards[id] as Dictionary
		var is_sel: bool = (id == selected)
		var lbl: Label = entry["lbl"] as Label
		lbl.text = TranslationServer.translate(VehicleRegistry.name_key(id))
		lbl.add_theme_color_override("font_color",
				Color(1.0, 0.84, 0.34, 1.0) if is_sel else Color(0.88, 0.80, 0.72, 0.85))
		(entry["panel"] as PanelContainer).add_theme_stylebox_override("panel", card_style(is_sel))


func scroll_into_view(selected: String) -> void:
	if not _cards.has(selected):
		return
	var card: Control = (_cards[selected] as Dictionary)["panel"] as Control
	var view_w: float = _scroll.size.x
	if view_w <= 0.0:
		return
	var target_x: float = card.position.x + card.size.x * 0.5 - view_w * 0.5
	var max_scroll: float = maxf(0.0, _strip.size.x - view_w)
	_scroll.scroll_horizontal = int(clampf(target_x, 0.0, max_scroll))


## Roster thumbnail; a pack's own `thumb.png`, else its base car's thumbnail.
static func thumbnail(id: String) -> Texture2D:
	if VehicleRegistry.is_pack(id) and not VehicleRegistry.pack_dir(id).is_empty():
		var path: String = VehicleRegistry.pack_dir(id).path_join(THUMB_FILE)
		var img: Image = Image.new()
		if FileAccess.file_exists(path) and img.load(path) == OK:
			return ImageTexture.create_from_image(img)
	return load(ROSTER_DIR + "thumb_%s.png" % VehicleRegistry.base_id(id)) as Texture2D


static func card_style(selected: bool) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.18, 0.11, 0.07, 0.98) if selected else Color(0.10, 0.06, 0.05, 0.92)
	sb.border_color = Color(1.0, 0.56, 0.10, 1.0) if selected else Color(0.38, 0.25, 0.18, 0.75)
	sb.set_border_width_all(4 if selected else 2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 8.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	return sb


static func _badge() -> Label:
	var badge: Label = Label.new()
	badge.name = "PackBadge"
	badge.text = TranslationServer.translate("GARAGE_PACK_BADGE")
	badge.add_theme_font_size_override("font_size", 13)
	badge.add_theme_color_override("font_color", Color(0.10, 0.06, 0.05))
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(1.0, 0.72, 0.22)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 6.0
	sb.content_margin_right = 6.0
	badge.add_theme_stylebox_override("normal", sb)
	badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return badge


## The theme's slant grows with the button height: on these tall arrows it would cover a card.
static func straighten(btn: Button) -> void:
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var sb: StyleBoxFlat = btn.get_theme_stylebox(state).duplicate() as StyleBoxFlat
		sb.skew = Vector2.ZERO
		btn.add_theme_stylebox_override(state, sb)
