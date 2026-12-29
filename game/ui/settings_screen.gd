## Settings Screen (`ui:settings`, T-019, specs/game-design.md §1, §10).
## Edits ProfileStore fields and writes local TuningConfig keys (`controls.tilt_enabled`,
## `controls.gyro_max_tilt_deg`, `camera.shake_enabled`, `controls.debug_gestures`, `audio.music_enabled`,
## `haptics.master_strength`) with zero duplication. All strings via `tr()`. Credits overlay (T-036).
class_name SettingsScreen
extends Control

const REF_ID: String = "ui:settings"

signal back_requested

var profile: ProfileStore = null

@onready var _safe: MarginContainer = $Safe
@onready var _back_btn: Button = $Safe/VBox/Header/BackBtn
@onready var _title_lbl: Label = $Safe/VBox/Header/TitleLabel
@onready var _left_col: VBoxContainer = $Safe/VBox/Card/Columns/LeftCol
@onready var _right_col: VBoxContainer = $Safe/VBox/Card/Columns/RightCol

var _labels: Dictionary = {}
var _buttons: Dictionary = {}
var _nick_edit: LineEdit = null
var _credits: CreditsPanel = null


func _ready() -> void:
	_build_rows()
	if profile == null:
		profile = ProfileStore.load_default()
		profile.apply_locale()
	_apply_safe_area()
	_back_btn.pressed.connect(_on_back)
	refresh_labels()


func set_profile(p: ProfileStore) -> void:
	profile = p
	if is_node_ready():
		refresh_labels()


func _build_rows() -> void:
	_nick_edit = LineEdit.new()
	_nick_edit.custom_minimum_size = Vector2(260, 56)
	_nick_edit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_nick_edit.max_length = ProfileStore.MAX_NICKNAME_LEN
	_nick_edit.text_submitted.connect(_on_nickname_commit)
	_nick_edit.focus_exited.connect(func() -> void: _on_nickname_commit(_nick_edit.text))
	_add_row(_left_col, "nickname", "SETTINGS_NICKNAME", _nick_edit)
	_add_button_row(_left_col, "tilt_on", "SETTINGS_TILT_STEER", _toggle_tilt)
	_add_button_row(_left_col, "tilt_preset", "SETTINGS_TILT_PRESET", _cycle_tilt_preset)
	_add_button_row(_left_col, "shake", "SETTINGS_CAMERA_SHAKE", _toggle_shake)
	_add_button_row(_left_col, "quality", "SETTINGS_QUALITY", _cycle_quality)
	_add_button_row(_left_col, "language", "SETTINGS_LANGUAGE", _cycle_language)

	_add_button_row(_right_col, "sfx", "SETTINGS_AUDIO_SFX", _toggle_sfx)
	_add_button_row(_right_col, "music", "SETTINGS_AUDIO_MUSIC", _toggle_music)
	_add_button_row(_right_col, "haptics", "SETTINGS_HAPTICS", _toggle_haptics)
	_add_button_row(_right_col, "dbg_overlay", "SETTINGS_DBG_OVERLAY", _toggle_dbg_overlay)
	_add_button_row(_right_col, "dbg_gestures", "SETTINGS_DBG_GESTURES", _toggle_dbg_gestures)
	_add_button_row(_right_col, "credits", "SETTINGS_CREDITS", open_credits)
	_credits = CreditsPanel.new()
	_credits.name = "Credits"
	_credits.visible = false
	add_child(_credits)


func _add_button_row(col: VBoxContainer, id: String, label_key: String, cb: Callable) -> void:
	var btn: Button = Button.new()
	btn.custom_minimum_size = Vector2(260, 62)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.add_theme_font_size_override("font_size", 21)
	btn.pressed.connect(cb)
	_buttons[id] = btn
	_add_row(col, id, label_key, btn)


func _add_row(col: VBoxContainer, id: String, label_key: String, widget: Control) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 16)
	var lbl: Label = Label.new()
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 23)
	_labels[id] = {"node": lbl, "key": label_key}
	row.add_child(lbl)
	row.add_child(widget)
	col.add_child(row)


func refresh_labels() -> void:
	_title_lbl.text = tr("SETTINGS_TITLE")
	_back_btn.text = tr("SETTINGS_BACK")
	for entry: Variant in _labels.values():
		var d: Dictionary = entry as Dictionary
		(d["node"] as Label).text = tr(str(d["key"]))
	if profile == null or _nick_edit == null:
		return
	_nick_edit.text = profile.nickname
	_nick_edit.placeholder_text = tr("TITLE_NICKNAME_HINT")
	_set_btn("tilt_on", _on_off(Tuning.get_bool("controls.tilt_enabled")))
	var preset: String = ProfileStore.tilt_preset_of(Tuning.config)
	_set_btn("tilt_preset", _tilt_label(preset))
	_set_btn("shake", _on_off(Tuning.get_bool("camera.shake_enabled")))
	_set_btn("quality", _quality_label(profile.quality_preset))
	_set_btn("language", _lang_label(profile.language))
	_set_btn("sfx", _on_off(profile.audio_sfx))
	_set_btn("music", _on_off(profile.audio_music))
	_set_btn("haptics", _on_off(profile.haptics_enabled))
	_set_btn("dbg_overlay", _on_off(profile.debug_overlay))
	_set_btn("dbg_gestures", _on_off(Tuning.get_bool("controls.debug_gestures")))
	_set_btn("credits", tr("SETTINGS_CREDITS_SHOW"))


func _set_btn(id: String, text: String) -> void:
	var btn: Button = _buttons.get(id) as Button
	if btn != null:
		btn.text = text


func _on_off(on: bool) -> String:
	return tr("SETTINGS_ON") if on else tr("SETTINGS_OFF")


func _tilt_label(preset: String) -> String:
	if preset == "tight":
		return tr("SETTINGS_TILT_TIGHT")
	if preset == "wide":
		return tr("SETTINGS_TILT_WIDE")
	return tr("SETTINGS_TILT_NORMAL")


func _quality_label(q: String) -> String:
	if q == "high":
		return tr("SETTINGS_QUALITY_HIGH")
	if q == "low":
		return tr("SETTINGS_QUALITY_LOW")
	return tr("SETTINGS_QUALITY_AUTO")


func _lang_label(lang: String) -> String:
	if lang == "en":
		return tr("SETTINGS_LANG_EN")
	if lang == "pl":
		return tr("SETTINGS_LANG_PL")
	return tr("SETTINGS_LANG_AUTO")


func _on_nickname_commit(raw: String) -> void:
	if profile == null or _nick_edit == null:
		return
	profile.nickname = ProfileStore.sanitize_nickname(raw)
	_nick_edit.text = profile.nickname
	profile.save()


func _toggle_tilt() -> void:
	ProfileStore.apply_tilt_enabled(Tuning.config, not Tuning.get_bool("controls.tilt_enabled"))
	Tuning.save_now()
	refresh_labels()


func _cycle_tilt_preset() -> void:
	var cur: String = ProfileStore.tilt_preset_of(Tuning.config)
	var idx: int = ProfileStore.TILT_PRESETS.find(cur)
	var next: String = ProfileStore.TILT_PRESETS[(idx + 1) % ProfileStore.TILT_PRESETS.size()]
	ProfileStore.apply_tilt_preset(Tuning.config, next)
	Tuning.save_now()
	refresh_labels()


func _toggle_shake() -> void:
	Tuning.set_value("camera.shake_enabled", not Tuning.get_bool("camera.shake_enabled"))
	Tuning.save_now()
	refresh_labels()


func _cycle_quality() -> void:
	var idx: int = ProfileStore.QUALITY_PRESETS.find(profile.quality_preset)
	profile.quality_preset = ProfileStore.QUALITY_PRESETS[(idx + 1) % ProfileStore.QUALITY_PRESETS.size()]
	profile.apply_quality(Tuning.config, get_tree().root, true)
	Tuning.save_now()
	profile.save()
	refresh_labels()


func _cycle_language() -> void:
	var idx: int = ProfileStore.LANGUAGES.find(profile.language)
	profile.language = ProfileStore.LANGUAGES[(idx + 1) % ProfileStore.LANGUAGES.size()]
	profile.save()
	profile.apply_locale()
	refresh_labels()


func _toggle_sfx() -> void:
	profile.audio_sfx = not profile.audio_sfx
	AudioCatalog.set_sfx_enabled(profile.audio_sfx)
	profile.save()
	refresh_labels()


func _toggle_music() -> void:
	profile.audio_music = not profile.audio_music
	Tuning.set_value("audio.music_enabled", profile.audio_music)
	Tuning.save_now()
	profile.save()
	refresh_labels()


func _toggle_haptics() -> void:
	profile.haptics_enabled = not profile.haptics_enabled
	Tuning.set_value("haptics.master_strength", 1.0 if profile.haptics_enabled else 0.0)
	Tuning.save_now()
	profile.save()
	refresh_labels()


func _toggle_dbg_overlay() -> void:
	profile.debug_overlay = not profile.debug_overlay
	profile.save()
	refresh_labels()


func _toggle_dbg_gestures() -> void:
	ProfileStore.apply_debug_gestures(Tuning.config, not Tuning.get_bool("controls.debug_gestures"))
	Tuning.save_now()
	refresh_labels()


## Opens the Credits overlay (CC BY authors, ADR 0003).
func open_credits() -> void:
	if _credits != null:
		_credits.open()


func credits_panel() -> CreditsPanel:
	return _credits


func _on_back() -> void:
	if _credits != null and _credits.visible:
		_credits.close()
		return
	if profile != null:
		profile.save()
	back_requested.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		refresh_labels()
	elif what == NOTIFICATION_RESIZED and is_node_ready():
		_apply_safe_area()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree():
		_on_back()


func _apply_safe_area() -> void:
	var vp: Vector2 = get_viewport_rect().size
	var sa: Rect2i = DisplayServer.get_display_safe_area()
	var left: int = maxi(40, sa.position.x)
	var top: int = maxi(28, sa.position.y)
	var right: int = maxi(40, int(vp.x) - sa.end.x) if sa.size.x > 0 else 40
	var bottom: int = maxi(28, int(vp.y) - sa.end.y) if sa.size.y > 0 else 28
	_safe.add_theme_constant_override("margin_left", left)
	_safe.add_theme_constant_override("margin_top", top)
	_safe.add_theme_constant_override("margin_right", right)
	_safe.add_theme_constant_override("margin_bottom", bottom)
