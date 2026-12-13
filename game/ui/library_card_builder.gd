## Static UI builders for `VehicleLibraryScreen` (T-027b + T-056b): builds vehicle & arena catalog
## cards and styles the Cars / Arenas tab switcher buttons.
## Public (static): `build_card(e, is_arena, on_press, on_delete) -> Dictionary`,
## `style_tabs(veh_btn, arena_btn, is_arena)`.
class_name LibraryCardBuilder
extends RefCounted

const CARD_WIDTH: float = 352.0
const THUMB_SIZE: Vector2 = Vector2(320, 200)
const PLACEHOLDER_COLOR: Color = Color(0.07, 0.045, 0.04, 1.0)


static func build_card(e: Dictionary, is_arena: bool, on_press: Callable, on_delete: Callable) -> Dictionary:
	var id: String = str(e["id"])
	var panel := PanelContainer.new()
	panel.name = "Card_" + id
	panel.custom_minimum_size = Vector2(CARD_WIDTH, 0)
	panel.add_theme_stylebox_override("panel", GarageCarousel.card_style(false))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	var thumb_bg := PanelContainer.new()
	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = PLACEHOLDER_COLOR
	bg_style.set_corner_radius_all(6)
	thumb_bg.add_theme_stylebox_override("panel", bg_style)
	box.add_child(thumb_bg)
	var thumb := TextureRect.new()
	thumb.name = "Thumb"
	thumb.custom_minimum_size = THUMB_SIZE
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	thumb_bg.add_child(thumb)
	box.add_child(_label(str(e["name"]).to_upper(), 26, Color(1.0, 0.84, 0.34)))
	if is_arena:
		var mode_key: String = "LIB_ARENA_MISSIONS_ONLY" if bool(e.get("missions_only", false)) else \
			("LIB_ARENA_BATTLE_MISSIONS" if bool(e.get("has_missions", false)) else "LIB_ARENA_BATTLE")
		box.add_child(_label(TranslationServer.translate(mode_key), 19, Color(0.95, 0.86, 0.78, 0.92)))
		box.add_child(_label(str(e.get("description", "")), 18, Color(0.86, 0.80, 0.74, 0.88)))
	else:
		var base_name: String = TranslationServer.translate(VehicleRegistry.name_key(str(e["base"])))
		box.add_child(_label(TranslationServer.translate("LIB_BASE") % base_name, 19, Color(0.95, 0.86, 0.78, 0.92)))
		box.add_child(_label(_summary(e["physics"] as Dictionary), 19, Color(0.95, 0.86, 0.78, 0.92)))
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	var btn := Button.new()
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 62)
	btn.add_theme_font_size_override("font_size", 22)
	btn.pressed.connect(on_press)
	actions.add_child(btn)
	var del_btn: Button = null
	if is_arena:
		del_btn = Button.new()
		del_btn.custom_minimum_size = Vector2(108, 62)
		del_btn.add_theme_font_size_override("font_size", 20)
		del_btn.text = TranslationServer.translate("GARAGE_DELETE_PACK")
		del_btn.pressed.connect(on_delete)
		actions.add_child(del_btn)
	box.add_child(actions)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 14)
	bar.max_value = 1.0
	bar.show_percentage = false
	bar.modulate.a = 0.0
	box.add_child(bar)
	return {"panel": panel, "thumb": thumb, "button": btn, "delete": del_btn, "bar": bar}


static func style_tabs(veh_btn: Button, arena_btn: Button, is_arena: bool) -> void:
	for pair: Array in [[veh_btn, not is_arena], [arena_btn, is_arena]]:
		var b: Button = pair[0] as Button
		var on: bool = bool(pair[1])
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.24, 0.14, 0.08, 0.98) if on else Color(0.11, 0.07, 0.06, 0.88)
		sb.border_width_bottom = 4 if on else 0
		sb.border_color = Color(1.0, 0.62, 0.14, 1.0)
		sb.set_corner_radius_all(6)
		for st: String in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, sb)
		b.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42) if on else Color(0.76, 0.69, 0.63))


static func arena_texture(id: String, tex_dir: String) -> Texture2D:
	if ArenaRegistry.is_pack(id):
		var tp: String = ArenaRegistry.pack_dir(id).path_join("thumb.png")
		if FileAccess.file_exists(tp):
			var img := Image.new()
			if img.load(tp) == OK:
				return ImageTexture.create_from_image(img)
		return null
	return load(tex_dir + "arena_%s.png" % id) as Texture2D


static func _summary(physics: Dictionary) -> String:
	if physics.is_empty():
		return ""
	return TranslationServer.translate("LIB_STATS") % [int(physics.get("max_hp", 0)),
		float(physics.get("max_speed", 0.0)), float(physics.get("mass_kg", 0.0))]


static func _label(text: String, font_size: int, color: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return lbl
