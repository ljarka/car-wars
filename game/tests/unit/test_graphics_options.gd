## Graphics options (T-068): presets with single changes on top, saving, and the panel in Settings.
extends TestCase

const SETTINGS: String = "res://ui/settings_screen.tscn"
const PROFILE: String = "user://test_graphics_profile.json"
const ENV: String = "res://assets/look/world_environment_base.tres"
const PALETTE: String = "res://assets/look/sandbox_palette.tres"

var _prev_locale: String = "en"


func before_each() -> void:
	_prev_locale = TranslationServer.get_locale()


func after_each() -> void:
	TranslationServer.set_locale(_prev_locale)
	Tuning.reset_all()
	Tuning.save_now()
	get_tree().root.scaling_3d_scale = GraphicsOptions.base_scale()
	get_tree().root.msaa_3d = Viewport.MSAA_DISABLED
	if FileAccess.file_exists(PROFILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PROFILE))


func test_changes_sit_on_top_of_the_preset_and_survive_a_save() -> void:
	var store: ProfileStore = ProfileStore.new()
	store.quality_preset = "low"
	store.set_graphics("shadows", true)
	store.set_graphics("scale", 0.75)
	assert_true(bool(store.graphics_values()["shadows"]), "own choice wins over Low")
	assert_false(bool(store.graphics_values()["glow"]), "the rest stays Low")
	var copy: ProfileStore = ProfileStore.new()
	copy.from_dict(JSON.parse_string(JSON.stringify(store.to_dict())) as Dictionary)
	assert_eq(copy.graphics_values(), store.graphics_values(), "saved and loaded")
	store.set_graphics("shadows", false)
	assert_false(store.graphics.has("shadows"), "back to the preset's value = no change")


func test_a_broken_profile_entry_is_cleaned() -> void:
	assert_eq(GraphicsOptions.sanitize("x"), {}, "not a dictionary")
	assert_eq(GraphicsOptions.sanitize({"shadows": "yes", "scale": 9, "other": 1}), {"scale": 1.0}, "known and in range")


func test_apply_sets_flags_scale_and_smoothing() -> void:
	var vp: SubViewport = SubViewport.new()
	add_child(vp)
	var store: ProfileStore = ProfileStore.new()
	store.set_graphics("glow", false)
	store.set_graphics("scale", 0.5)
	store.set_graphics("smooth", true)
	store.apply_quality(Tuning.config, vp, false)
	assert_false(Tuning.get_bool("vfx.glow"), "own changes apply at boot too")
	assert_true(Tuning.get_bool("vfx.sun_shadows"), "shadows untouched")
	assert_near(vp.scaling_3d_scale, 0.5, 0.001, "render scale")
	assert_eq(vp.msaa_3d, Viewport.MSAA_4X, "smooth edges")
	store.graphics = {}
	store.apply_quality(Tuning.config, vp, true)
	assert_eq(vp.msaa_3d, Viewport.MSAA_DISABLED, "off again")
	vp.queue_free()


func test_scale_steps_wrap() -> void:
	assert_near(GraphicsOptions.next_scale(0.6), 0.75, 0.001, "next step")
	assert_near(GraphicsOptions.next_scale(0.8), 0.9, 0.001, "from a value between steps")
	assert_near(GraphicsOptions.next_scale(1.0), 0.5, 0.001, "wraps")


func test_panel_opens_from_settings_and_back_closes_it() -> void:
	var s: SettingsScreen = (load(SETTINGS) as PackedScene).instantiate() as SettingsScreen
	s.set_profile(ProfileStore.new(PROFILE))
	add_child(s)
	await await_process_frames(1)
	var panel: GraphicsPanel = s.graphics_panel()
	s.open_graphics()
	assert_true(panel.visible, "panel open")
	(panel.buttons["shadows"] as Button).pressed.emit()
	assert_false(Tuning.get_bool("vfx.sun_shadows"), "tap turns shadows off")
	assert_eq((panel.buttons["preset"] as Button).text, tr("SETTINGS_QUALITY_CUSTOM"), "preset reads Custom")
	(panel.buttons["preset"] as Button).pressed.emit()
	assert_true(Tuning.get_bool("vfx.sun_shadows"), "picking the preset clears the change")
	assert_eq(s.profile.quality_preset, "auto", "first tap returns to the same preset")
	s._on_back()
	assert_false(panel.visible, "Back closes the panel first")
	s.queue_free()


func test_set_graphics_sanitizes_ignores_unknown_and_prunes_redundant() -> void:
	var store: ProfileStore = ProfileStore.new()
	store.set_graphics("unknown", true)
	assert_true(store.graphics.is_empty(), "unknown key ignored")
	store.set_graphics("scale", 9.0)
	assert_true(store.graphics.is_empty(), "clamped 1.0 matches desktop Auto")
	store.set_graphics("scale", 0.1)
	assert_near(float(store.graphics["scale"]), 0.5, 0.001, "scale clamped to minimum")
	store.set_graphics("scale", GraphicsOptions.base_scale() + 0.0000001)
	assert_true(store.graphics.is_empty(), "float-approx equality clears override")
	var loaded: ProfileStore = ProfileStore.new()
	loaded.from_dict({"quality_preset": "auto", "graphics": {"shadows": true, "glow": true}})
	assert_true(loaded.graphics.is_empty(), "redundant overrides matching preset are pruned")
	assert_eq(GraphicsPanel.preset_label(loaded), tr("SETTINGS_QUALITY_AUTO"), "not Custom")


func test_panel_toggles_emit_tuning_changed_and_update_live_arena_look() -> void:
	var look: ArenaLook = ArenaLook.new()
	look.base_environment = load(ENV)
	look.palette = load(PALETTE)
	add_child(look)
	var s: SettingsScreen = (load(SETTINGS) as PackedScene).instantiate() as SettingsScreen
	s.set_profile(ProfileStore.new(PROFILE))
	add_child(s)
	await await_process_frames(1)
	var seen: PackedStringArray = PackedStringArray()
	var cb: Callable = func(key: String, _v: Variant) -> void: seen.append(key)
	Tuning.tuning_changed.connect(cb)
	s.open_graphics()
	var panel: GraphicsPanel = s.graphics_panel()
	(panel.buttons["shadows"] as Button).pressed.emit()
	assert_false(look.sun.shadow_enabled, "live ArenaLook updates shadows immediately")
	assert_true(seen.has("vfx.sun_shadows"), "tuning_changed emitted for vfx.sun_shadows")
	(panel.buttons["glow"] as Button).pressed.emit()
	assert_false(look.environment.glow_enabled, "live ArenaLook updates glow immediately")
	assert_true(seen.has("vfx.glow"), "tuning_changed emitted for vfx.glow")
	Tuning.tuning_changed.disconnect(cb)
	s.queue_free()
	remove_child(look)
	assert_false(Tuning.tuning_changed.is_connected(look._on_tuning_changed), "ArenaLook disconnects on exit")
	look.free()
	await await_process_frames(1)


func test_graphics_translation_keys_resolve_in_en_and_pl() -> void:
	var keys: PackedStringArray = PackedStringArray(["GRAPHICS_TITLE", "SETTINGS_QUALITY_CUSTOM"])
	for id: String in GraphicsPanel.ROWS:
		keys.append(str(GraphicsPanel.ROWS[id][0]))
		keys.append(str(GraphicsPanel.ROWS[id][1]))
	for loc: String in ["en", "pl"]:
		TranslationServer.set_locale(loc)
		for k: String in keys:
			assert_true(TranslationServer.translate(k) != k, "%s key '%s' translated" % [loc, k])
