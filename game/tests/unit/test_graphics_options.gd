## Graphics options (T-068): presets with single changes on top, saving, and the panel in Settings.
extends TestCase

const SETTINGS: String = "res://ui/settings_screen.tscn"
const PROFILE: String = "user://test_graphics_profile.json"


func after_each() -> void:
	get_tree().root.scaling_3d_scale = GraphicsOptions.base_scale()
	get_tree().root.msaa_3d = Viewport.MSAA_DISABLED
	if FileAccess.file_exists(PROFILE):
		DirAccess.remove_absolute(PROFILE)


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
