## TuningConfig (ADR 0009): project files consistent, coercion, step quantization + exact JSON
## round trip, override sanitizing, diff/import/reset, hash stability, 2P session config.
extends TestCase

const SCHEMA: Dictionary = {
	"driving.grip": {"type": "float", "min": 0.0, "max": 10.0, "step": 0.1, "unit": "",
		"label_en": "Grip", "label_pl": "Przyczepność"},
	"vehicles.car.max_hp": {"type": "int", "min": 10, "max": 500, "step": 5, "unit": "HP",
		"label_en": "HP", "label_pl": "HP"},
	"controls.tilt_enabled": {"type": "bool", "unit": "", "label_en": "Tilt", "label_pl": "Przechył"},
	"camera.distance_m": {"type": "float", "min": 2.0, "max": 12.0, "step": 0.05, "unit": "m",
		"label_en": "Distance", "label_pl": "Odległość"},
}
const DEFAULTS: Dictionary = {"driving.grip": 2.0, "vehicles.car.max_hp": 100.0,
	"controls.tilt_enabled": true, "camera.distance_m": 6.5}


func _cfg() -> TuningConfig:
	return TuningConfig.new(SCHEMA, DEFAULTS)


func test_project_files_are_consistent() -> void:
	var cfg: TuningConfig = TuningConfig.from_files("res://config/tuning_schema.json",
			"res://config/default_tuning.json")
	assert_eq(cfg.validate(), PackedStringArray(), "schema <-> defaults")
	for key: String in ["vehicles.prototype.max_speed", "controls.tilt_enabled",
			"controls.debug_gestures", "driving.boost_cost"]:
		assert_true(cfg.schema.has_key(key), "has %s" % key)
	assert_eq(cfg.get_value("vehicles.prototype.max_hp"), 100, "int coerced from JSON float")


func test_validate_reports_mismatches() -> void:
	var defaults: Dictionary = DEFAULTS.duplicate()
	defaults.erase("camera.distance_m")
	defaults["driving.unknown"] = 1.0
	defaults["driving.grip"] = 2.05
	var problems: PackedStringArray = TuningConfig.new(SCHEMA, defaults).validate()
	assert_eq(problems.size(), 3, "missing default, orphan default, off-grid default: %s" % str(problems))


func test_scopes() -> void:
	var cfg: TuningConfig = _cfg()
	assert_eq(cfg.schema.scope_of("driving.grip"), "sim", "driving")
	assert_eq(cfg.schema.scope_of("vehicles.car.max_hp"), "sim", "vehicles")
	assert_eq(cfg.schema.scope_of("camera.distance_m"), "local", "camera")
	assert_eq(cfg.schema.scope_of("banana.x"), "", "unknown")


func test_coercion_and_quantization() -> void:
	var cfg: TuningConfig = _cfg()
	assert_true(cfg.set_value("driving.grip", 3.14159), "float set")
	assert_eq(cfg.get_value("driving.grip"), 3.1, "quantized to 0.1")
	assert_true(cfg.set_value("driving.grip", 99.0), "clamped")
	assert_eq(cfg.get_value("driving.grip"), 10.0, "clamped to max")
	assert_true(cfg.set_value("vehicles.car.max_hp", 152.0), "int from float")
	assert_eq(cfg.get_value("vehicles.car.max_hp"), 150, "int snapped to step 5")
	assert_false(cfg.set_value("vehicles.car.max_hp", 150.5), "non-integral int rejected")
	assert_false(cfg.set_value("controls.tilt_enabled", 1), "bool needs true/false")
	assert_false(cfg.set_value("driving.grip", "3"), "string rejected")
	assert_false(cfg.set_value("nope.key", 1.0), "unknown key rejected")
	assert_eq(TuningSchema.quantize(2.0, 0.0, 0.1), 2.0, "no 2.0000000000000004")
	assert_eq(TuningSchema.quantize(0.3, 0.0, 0.1), 0.3, "0.3 exact")


func test_json_round_trip_is_exact() -> void:
	var cfg: TuningConfig = _cfg()
	cfg.set_value("driving.grip", 0.7)
	cfg.set_value("camera.distance_m", 7.35)
	cfg.set_value("vehicles.car.max_hp", 255.0)
	var json: String = cfg.overrides_json()
	var back: TuningConfig = _cfg()
	back.load_overrides_json(json)
	assert_eq(back.last_errors, PackedStringArray(), "clean reload")
	assert_eq(back.overrides(), cfg.overrides(), "identical overrides")
	assert_eq(back.overrides_json(), json, "identical JSON text")
	assert_eq(back.get_float("camera.distance_m"), 7.35, "bit-identical float")


func test_override_sanitizing() -> void:
	var cfg: TuningConfig = _cfg()
	cfg.load_overrides_json(JSON.stringify({"driving.grip": 50.0, "gone.key": 1.0,
		"controls.tilt_enabled": "yes", "camera.distance_m": 6.5, "vehicles.car.max_hp": 120.0}))
	assert_eq(cfg.overrides(), {"driving.grip": 10.0, "vehicles.car.max_hp": 120},
			"clamped kept, unknown/wrong-type/default dropped")
	assert_eq(cfg.last_errors.size(), 3, "dropped x2 + adjusted x1 logged: %s" % str(cfg.last_errors))
	cfg.load_overrides_json("not json")
	assert_eq(cfg.overrides(), {}, "garbage file ignored")


func test_diff_import_reset() -> void:
	var cfg: TuningConfig = _cfg()
	cfg.set_value("driving.grip", 2.5)
	cfg.set_value("camera.distance_m", 8.0)
	cfg.set_value("driving.grip", 2.0)
	assert_eq(JSON.parse_string(cfg.export_diff_json()), {"camera.distance_m": 8.0},
			"diff only has changed keys")
	var bad: PackedStringArray = cfg.import_patch_json(JSON.stringify({"driving.grip": 3.0,
		"camera.distance_m": 99.0}))
	assert_eq(bad.size(), 1, "out-of-range rejects the patch")
	assert_eq(cfg.get_value("driving.grip"), 2.0, "all-or-nothing: grip untouched")
	assert_eq(cfg.import_patch_json("{\"driving.grip\": 3.0, \"x.y\": 1}").size(), 1, "unknown key")
	assert_eq(cfg.import_patch_json("{\"driving.grip\": 3.0}"), PackedStringArray(), "valid")
	assert_eq(cfg.get_value("driving.grip"), 3.0, "applied")
	cfg.reset_tab("driving")
	assert_eq(cfg.get_value("driving.grip"), 2.0, "tab reset")
	assert_eq(cfg.get_value("camera.distance_m"), 8.0, "other tab kept")
	cfg.reset_all()
	assert_eq(cfg.overrides(), {}, "reset all")


func test_hashes_are_canonical() -> void:
	var a: TuningConfig = _cfg()
	var reordered: Dictionary = {}
	var keys: Array = SCHEMA.keys()
	keys.reverse()
	for key: Variant in keys:
		reordered[key] = SCHEMA[key]
	var b: TuningConfig = TuningConfig.new(reordered, DEFAULTS)
	assert_eq(a.sim_schema_hash(), b.sim_schema_hash(), "schema hash ignores key order")
	assert_eq(a.sim_defaults_hash(), b.sim_defaults_hash(), "defaults hash ignores key order")
	assert_eq(a.sim_schema_hash().length(), 64, "sha256 hex")
	var labels: Dictionary = SCHEMA.duplicate(true)
	labels["driving.grip"]["label_en"] = "Changed"
	assert_eq(TuningConfig.new(labels, DEFAULTS).sim_schema_hash(), a.sim_schema_hash(), "labels ignored")
	var local_only: Dictionary = DEFAULTS.duplicate()
	local_only["camera.distance_m"] = 9.0
	assert_eq(TuningConfig.new(SCHEMA, local_only).sim_defaults_hash(), a.sim_defaults_hash(),
			"local defaults do not affect the sim hash")
	var sim_changed: Dictionary = DEFAULTS.duplicate()
	sim_changed["driving.grip"] = 2.1
	assert_true(TuningConfig.new(SCHEMA, sim_changed).sim_defaults_hash() != a.sim_defaults_hash(),
			"sim default change alters the hash")
	var config_before: String = a.sim_config_hash()
	a.set_value("driving.grip", 4.0)
	assert_true(a.sim_config_hash() != config_before, "config hash follows overrides")


func test_session_config_and_restore() -> void:
	var host: TuningConfig = _cfg()
	host.set_value("driving.grip", 4.0)
	host.set_value("camera.distance_m", 3.0)
	assert_eq(host.host_sim_diff(), {"driving.grip": 4.0}, "host sends sim overrides only")
	var guest: TuningConfig = _cfg()
	guest.set_value("vehicles.car.max_hp", 300.0)
	guest.set_value("camera.distance_m", 9.0)
	assert_eq(guest.session_config(host.host_sim_diff()), PackedStringArray(), "session ok")
	assert_eq(guest.get_value("driving.grip"), 4.0, "host diff applied")
	assert_eq(guest.get_value("vehicles.car.max_hp"), 100, "own sim override ignored")
	assert_eq(guest.get_value("camera.distance_m"), 9.0, "own local override kept")
	assert_eq(guest.sim_config_hash(), host.sim_config_hash(), "both phones simulate the same numbers")
	assert_false(guest.set_value("driving.grip", 1.0), "sim read-only in session")
	assert_true(guest.set_value("camera.distance_m", 4.0), "local editable in session")
	assert_eq(guest.session_config({"camera.distance_m": 3.0}).size(), 1, "local key in diff rejected")
	guest.restore_local_overrides()
	assert_false(guest.in_session(), "session ended")
	assert_eq(guest.get_value("vehicles.car.max_hp"), 300, "own sim override restored")
	assert_eq(guest.get_value("driving.grip"), 2.0, "host diff gone")
