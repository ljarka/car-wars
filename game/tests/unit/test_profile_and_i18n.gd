## Unit tests for `ProfileStore`, EN+PL `strings.csv` coverage, and Title/Settings/Results UI (T-019).
extends TestCase

const TEST_DIR: String = "user://test_profile_t019"

var _prev_locale: String = "en"


func before_each() -> void:
	_prev_locale = TranslationServer.get_locale()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TEST_DIR))


func after_each() -> void:
	TranslationServer.set_locale(_prev_locale)
	Tuning.reset_all()
	Tuning.save_now()
	var dir_abs: String = ProjectSettings.globalize_path(TEST_DIR)
	var d: DirAccess = DirAccess.open(dir_abs)
	if d != null:
		d.list_dir_begin()
		var f: String = d.get_next()
		while not f.is_empty():
			if not d.current_is_dir():
				d.remove(f)
			f = d.get_next()
		d.list_dir_end()


func test_profile_defaults_and_atomic_save_roundtrip() -> void:
	var p: String = TEST_DIR + "/roundtrip.json"
	var store: ProfileStore = ProfileStore.new(p)
	assert_eq(store.load_from_disk(), false, "missing file returns false")
	assert_eq(store.recovered_from_corruption, false, "missing file is not corruption")
	assert_eq(store.nickname, ProfileStore.DEFAULT_NICKNAME, "default nickname")
	assert_eq(store.preferred_car, ProfileStore.DEFAULT_CAR, "default car")
	assert_eq(store.schema_version, ProfileStore.SCHEMA_VERSION, "schema_version == 1")
	assert_eq(store.quality_preset, "auto", "default quality")
	assert_eq(store.language, "auto", "default language")

	store.nickname = "  MadMax_1234567890_EXTRA  "
	store.preferred_car = "viper"
	store.audio_sfx = false
	store.audio_music = false
	store.haptics_enabled = false
	store.debug_overlay = true
	store.quality_preset = "low"
	store.language = "pl"
	store.record_match(true)
	store.record_match(true)
	store.record_match(false)
	assert_true(store.save(), "atomic save succeeds")
	assert_true(not FileAccess.file_exists(p + ".tmp"), "temp file cleaned up by rename")

	var reloaded: ProfileStore = ProfileStore.new(p)
	assert_true(reloaded.load_from_disk(), "reload succeeds")
	assert_eq(reloaded.nickname, "MadMax_123456789", "nickname trimmed & capped at 16 chars")
	assert_eq(reloaded.preferred_car, "viper", "car persisted")
	assert_eq(reloaded.audio_sfx, false, "audio_sfx persisted")
	assert_eq(reloaded.audio_music, false, "audio_music persisted")
	assert_eq(reloaded.haptics_enabled, false, "haptics persisted")
	assert_eq(reloaded.debug_overlay, true, "debug_overlay persisted")
	assert_eq(reloaded.quality_preset, "low", "quality persisted")
	assert_eq(reloaded.language, "pl", "language persisted")
	assert_eq(reloaded.wins, 2, "wins persisted")
	assert_eq(reloaded.losses, 1, "losses persisted")


func test_corrupted_file_recovers_safely_to_defaults() -> void:
	var p: String = TEST_DIR + "/corrupt.json"
	var f: FileAccess = FileAccess.open(p, FileAccess.WRITE)
	f.store_string("{not valid json!!!")
	f.close()

	var store: ProfileStore = ProfileStore.new(p)
	assert_eq(store.load_from_disk(), false, "corrupted JSON returns false")
	assert_true(store.recovered_from_corruption, "flags corruption recovery")
	assert_eq(store.nickname, ProfileStore.DEFAULT_NICKNAME, "falls back to default nickname")
	assert_eq(store.wins, 0, "falls back to 0 wins")

	var f2: FileAccess = FileAccess.open(p, FileAccess.WRITE)
	f2.store_string("[1, 2, 3]")
	f2.close()
	assert_eq(store.load_from_disk(), false, "non-dict JSON returns false")
	assert_true(store.recovered_from_corruption, "flags non-dict recovery")


func test_schema_migration_v0_to_v1_and_strips_tuning_duplicates() -> void:
	var legacy: Dictionary = {
		"player_name": "Kuba",
		"vehicle": "interceptor",
		"quality": "high",
		"lang": "pl",
		"wins": 5,
		"losses": 2,
		"tilt_preset": "tight",
		"tilt_enabled": false,
		"debug_gestures": true,
	}
	var migrated: Dictionary = ProfileStore.migrate(legacy)
	assert_eq(int(migrated["schema_version"]), 1, "migrated to schema_version 1")
	assert_eq(str(migrated["nickname"]), "Kuba", "player_name -> nickname")
	assert_eq(str(migrated["preferred_car"]), "interceptor", "vehicle -> preferred_car")
	assert_eq(str(migrated["quality_preset"]), "high", "quality -> quality_preset")
	assert_eq(str(migrated["language"]), "pl", "lang -> language")
	assert_true(not migrated.has("tilt_preset"), "legacy tilt_preset stripped")
	assert_true(not migrated.has("tilt_enabled"), "legacy tilt_enabled stripped")
	assert_true(not migrated.has("debug_gestures"), "legacy debug_gestures stripped")

	var p: String = TEST_DIR + "/legacy.json"
	var f: FileAccess = FileAccess.open(p, FileAccess.WRITE)
	f.store_string(JSON.stringify(legacy))
	f.close()
	var store: ProfileStore = ProfileStore.new(p)
	assert_true(store.load_from_disk(), "loads legacy v0 file via migration")
	assert_eq(store.nickname, "Kuba", "loaded migrated nickname")
	assert_eq(store.wins, 5, "preserved wins")


func test_single_source_of_truth_tuning_helpers() -> void:
	var cfg: TuningConfig = Tuning.config
	ProfileStore.apply_tilt_preset(cfg, "tight")
	assert_near(cfg.get_float("controls.gyro_max_tilt_deg"), 25.0, 0.01, "tight = 25 deg")
	assert_eq(ProfileStore.tilt_preset_of(cfg), "tight", "reads back tight")
	ProfileStore.apply_tilt_preset(cfg, "wide")
	assert_near(cfg.get_float("controls.gyro_max_tilt_deg"), 45.0, 0.01, "wide = 45 deg")
	assert_eq(ProfileStore.tilt_preset_of(cfg), "wide", "reads back wide")
	ProfileStore.apply_tilt_enabled(cfg, false)
	assert_eq(cfg.get_bool("controls.tilt_enabled"), false, "tilt_enabled -> TuningConfig")
	ProfileStore.apply_debug_gestures(cfg, true)
	assert_eq(cfg.get_bool("controls.debug_gestures"), true, "debug_gestures -> TuningConfig")
	var dumped: Dictionary = ProfileStore.new().to_dict()
	assert_true(not dumped.has("tilt_preset") and not dumped.has("tilt_enabled") \
			and not dumped.has("debug_gestures"), "profile JSON never duplicates tuning keys")


func test_strings_csv_has_100_percent_en_and_pl_coverage() -> void:
	var f: FileAccess = FileAccess.open("res://translations/strings.csv", FileAccess.READ)
	assert_true(f != null, "strings.csv readable")
	var header: PackedStringArray = f.get_csv_line()
	assert_eq(header.size(), 3, "header has 3 columns (keys,en,pl)")
	var count: int = 0
	var missing: PackedStringArray = PackedStringArray()
	while not f.eof_reached():
		var row: PackedStringArray = f.get_csv_line()
		if row.size() == 1 and row[0].strip_edges().is_empty():
			continue
		assert_eq(row.size(), 3, "row %s has 3 columns" % (row[0] if row.size() > 0 else "?"))
		var key: String = row[0].strip_edges()
		if key.is_empty() or row[1].strip_edges().is_empty() or row[2].strip_edges().is_empty():
			missing.append(key)
		count += 1
	assert_true(count >= 150, "strings.csv has full key set (got %d)" % count)
	assert_eq(missing.size(), 0, "no empty EN/PL translations: %s" % ", ".join(missing))

	# Verify TranslationServer resolves EN and PL for core menu/special/net keys.
	var check_keys: PackedStringArray = PackedStringArray([
		"TITLE_SOLO", "TITLE_2P", "SETTINGS_TITLE", "RESULTS_REMATCH",
		"SPC_COMPACTOR", "SPC_SWARM_STORM", "NET_REJECT_FULL", "NET_DISCONNECT_TIMEOUT",
		"TITLE_TOURNAMENT", "TOUR_TITLE", "TOUR_LOST_HINT", "SETTINGS_CAMERA_SHAKE",
		"GRAPHICS_TITLE", "SETTINGS_QUALITY_CUSTOM", "GRAPHICS_SMOOTH",
	])
	for loc: String in ["en", "pl"]:
		TranslationServer.set_locale(loc)
		for k: String in check_keys:
			assert_true(TranslationServer.translate(k) != k,
					"%s key '%s' translated" % [loc, k])


func test_title_settings_and_results_screens_translate_en_and_pl() -> void:
	var store: ProfileStore = ProfileStore.new(TEST_DIR + "/ui_test.json")
	store.nickname = "Tester"
	store.wins = 3
	store.losses = 1

	var title: TitleScreen = (load("res://ui/title_screen.tscn") as PackedScene).instantiate() as TitleScreen
	title.set_profile(store)
	add_child(title)
	TranslationServer.set_locale("pl")
	title.refresh_labels()
	assert_eq(title.REF_ID, "ui:title", "Title REF_ID")
	var solo_btn: Button = title.get_node("Safe/VBox/Center/Card/CardBox/SoloBtn") as Button
	assert_eq(solo_btn.text, "SOLO Z BOTEM", "Title translates to PL")
	title.queue_free()

	var settings: SettingsScreen = (load("res://ui/settings_screen.tscn") as PackedScene).instantiate() as SettingsScreen
	settings.set_profile(store)
	add_child(settings)
	assert_eq(settings.REF_ID, "ui:settings", "Settings REF_ID")
	var title_lbl: Label = settings.get_node("Safe/VBox/Header/TitleLabel") as Label
	assert_eq(title_lbl.text, "USTAWIENIA", "Settings translates to PL")
	settings.queue_free()

	var results: ResultsScreen = (load("res://ui/results_screen.tscn") as PackedScene).instantiate() as ResultsScreen
	add_child(results)
	results.configure(0, 0, 2, 1, 410, store)
	assert_eq(results.REF_ID, "ui:results", "Results REF_ID")
	var out_lbl: Label = results.get_node("Safe/Center/Card/Box/OutcomeLabel") as Label
	assert_eq(out_lbl.text, "ZWYCIĘSTWO!", "Results Victory translates to PL")
	results.queue_free()
	await await_process_frames(1)


## T-038: the Graphics quality preset used to be saved but never applied. Low turns shadows +
## glow off; switching away turns them back on; desktop keeps the full render scale.
func test_quality_preset_drives_low_quality_and_render_scale() -> void:
	var store: ProfileStore = ProfileStore.new()
	var cfg: TuningConfig = Tuning.config
	var vp: SubViewport = SubViewport.new()
	add_child(vp)
	store.quality_preset = "low"
	store.apply_quality(cfg, vp, true)
	assert_true(cfg.get_bool("vfx.low_quality"), "Low -> fewer particles")
	assert_false(cfg.get_bool("vfx.sun_shadows") or cfg.get_bool("vfx.glow"), "Low -> no shadows / glow")
	assert_near(vp.scaling_3d_scale, 1.0, 0.001, "desktop renders at full scale")
	store.quality_preset = "high"
	store.apply_quality(cfg, vp, true)
	assert_false(cfg.get_bool("vfx.low_quality"), "High -> full particles")
	assert_true(cfg.get_bool("vfx.sun_shadows") and cfg.get_bool("vfx.glow"), "High -> shadows / glow back on")
	store.quality_preset = "auto"
	cfg.set_value("vfx.low_quality", true)
	store.apply_quality(cfg, vp, false)
	assert_true(cfg.get_bool("vfx.low_quality"), "boot keeps a TUNE override with Auto")
	var auto_scale: float = float(ProjectSettings.get_setting("rendering/scaling_3d/scale.android"))
	assert_near(auto_scale, 0.6, 0.001, "T-042: Auto renders at 60 % on Android")
	assert_true(float(GraphicsOptions.PRESETS["low"]["phone_scale"]) < auto_scale, "Low below Auto")
	assert_true(float(GraphicsOptions.PRESETS["high"]["phone_scale"]) > auto_scale, "High above Auto")
	vp.queue_free()
