## 2P match mode switch of the Host's Arena Select (T-059): DUEL / TOGETHER VS BOTS.
## Public: `coop`, `build()`, `refresh()`, signal `changed()`,
## static `chip_style(selected)` (shared with the difficulty buttons), `describe(mode) -> String` (the same choice as one line for the lobby panel).
class_name TwoPlayerModeRow
extends HBoxContainer

signal changed

const KEYS: PackedStringArray = ["MODE_2P_DUEL", "MODE_2P_COOP"]
const ON_COLOR: Color = Color(1.0, 0.88, 0.42, 1.0)
const OFF_COLOR: Color = Color(0.76, 0.69, 0.63, 0.85)

var coop: bool = false

var _btns: Array[Button] = []


func build() -> void:
	add_theme_constant_override("separation", 8)
	for i: int in KEYS.size():
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(150, 62)
		btn.add_theme_font_size_override("font_size", 21)
		btn.pressed.connect(func() -> void:
			coop = i == 1
			changed.emit())
		add_child(btn)
		_btns.append(btn)


func refresh() -> void:
	for i: int in _btns.size():
		var on: bool = coop == (i == 1)
		_btns[i].text = tr(KEYS[i])
		for st: String in ["normal", "hover", "pressed", "focus"]:
			_btns[i].add_theme_stylebox_override(st, chip_style(on))
		_btns[i].add_theme_color_override("font_color", ON_COLOR if on else OFF_COLOR)


static func chip_style(selected: bool) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.20, 0.12, 0.07, 0.98) if selected else Color(0.11, 0.07, 0.06, 0.90)
	sb.border_width_bottom = 4 if selected else 0
	sb.border_color = Color(1.0, 0.58, 0.12, 1.0)
	sb.skew = Vector2(0.14, 0.0)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 18.0
	sb.content_margin_right = 18.0
	return sb


static func describe(mode: LobbyMode) -> String:
	var name_text: String = TranslationServer.translate(KEYS[1 if mode.coop else 0])
	if not mode.coop:
		return name_text
	return "%s (%s)" % [name_text, TranslationServer.translate(LobbyMode.LEVEL_KEYS[mode.difficulty])]
