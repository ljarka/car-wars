## Vehicle packs, pure parts (T-027a, ADR 0023): manifest validation, the physics overlay
## (template ranges, all-or-nothing, outside the 2P tuning hashes) and the registry entries.
extends TestCase

const VID: String = "pack.unit_buggy"


func after_each() -> void:
	VehicleRegistry.unregister_pack(VID)
	Tuning.config.packs.unregister(VID)


func _physics() -> Dictionary:
	return PackFixture.base_physics(VehicleRegistry.BRUISER)


func test_valid_manifest_parses() -> void:
	var m: PackManifest = PackManifest.new()
	var problems: PackedStringArray = m.parse(JSON.stringify(
			PackFixture.manifest("unit_buggy", VehicleRegistry.BRUISER, _physics())))
	assert_eq(problems, PackedStringArray(), "valid manifest")
	assert_eq(m.vehicle_id(), VID, "namespaced id")
	assert_eq(m.special, "spc:bass_quake", "Special read")


func test_invalid_manifests_are_rejected() -> void:
	var cases: Dictionary = {
		"bad id": {"id": "Bad Id!"}, "format": {"format": 2}, "base": {"base": "tank"},
		"chassis": {"chassis": "hover"}, "special": {"special": "spc:laser"},
		"compactor off crusher": {"special": "spc:compactor"}, "charges": {"charges": 9},
		"model path": {"model": "../evil.glb"}, "not glb": {"model": "car.gd"},
		"forward": {"model_forward": "+x"}, "name": {"name": ""}, "version": {"version": 0},
	}
	for label: String in cases.keys():
		var data: Dictionary = PackFixture.manifest("unit_buggy", VehicleRegistry.BRUISER, _physics())
		data.merge(cases[label], true)
		var problems: PackedStringArray = PackManifest.new().parse(JSON.stringify(data))
		assert_eq(problems.size(), 1, "%s -> exactly one problem: %s" % [label, str(problems)])
	assert_false(PackManifest.new().parse("not json").is_empty(), "garbage rejected")
	var crusher: Dictionary = PackFixture.manifest("unit_buggy", VehicleRegistry.CRUSHER, _physics())
	assert_eq(PackManifest.new().parse(JSON.stringify(crusher)), PackedStringArray(),
			"Compactor is fine on a Crusher base")


func test_overlay_values_validation_and_hashes() -> void:
	var cfg: TuningConfig = Tuning.config
	var schema_hash: String = cfg.sim_schema_hash()
	var config_hash: String = cfg.sim_config_hash()
	var physics: Dictionary = _physics()
	physics["mass_kg"] = 2500.0
	assert_eq(cfg.packs.register(VID, physics), PackedStringArray(), "registered")
	assert_eq(cfg.get_float("vehicles.%s.mass_kg" % VID), 2500.0, "overlay value read")
	assert_eq(cfg.default_value("vehicles.%s.mass_kg" % VID), 2500.0, "default_value too")
	assert_eq(cfg.get_int("vehicles.%s.max_hp" % VID), 140, "int field")
	assert_eq(cfg.sim_schema_hash(), schema_hash, "schema hash unchanged")
	assert_eq(cfg.sim_config_hash(), config_hash, "config hash unchanged")
	var hash_a: String = cfg.packs.pack_hash(VID)
	physics["mass_kg"] = 2510.0
	cfg.packs.register(VID, physics)
	assert_true(hash_a != cfg.packs.pack_hash(VID), "pack hash follows the values")


func test_overlay_rejects_whole_set() -> void:
	var cfg: TuningConfig = Tuning.config
	var bad: Dictionary = _physics()
	bad["mass_kg"] = 99999.0
	bad["wings"] = 2
	bad.erase("max_hp")
	assert_eq(cfg.packs.register(VID, bad).size(), 3, "out of range, unknown, missing")
	assert_false(cfg.packs.has(VID), "nothing registered")


func test_registry_entries() -> void:
	var m: PackManifest = PackManifest.from_dict(PackFixture.manifest("unit_buggy",
			VehicleRegistry.BRUISER, _physics()))
	m.name = "Dune Buggy"
	VehicleRegistry.register_pack(m, PackedScene.new(), "user://x")
	assert_true(VehicleRegistry.has(VID), "has pack")
	assert_false(VehicleRegistry.ids().has(VID), "ids() stays roster only")
	assert_eq(VehicleRegistry.pack_ids(), PackedStringArray([VID]), "pack_ids")
	assert_eq(VehicleRegistry.ref_id(VID), "veh:pack.unit_buggy", "ref id")
	assert_eq(VehicleRegistry.tuning_prefix(VID), "vehicles.pack.unit_buggy.", "tuning prefix")
	assert_eq(VehicleRegistry.special_id(VID), "spc:bass_quake", "Special")
	assert_eq(VehicleRegistry.special_charges(VID), 2, "charges")
	assert_eq(VehicleRegistry.name_key(VID), "Dune Buggy", "raw name")
	assert_eq(VehicleRegistry.base_id(VID), VehicleRegistry.BRUISER, "base")
	assert_eq(VehicleRegistry.scene_path(VID), VehicleRegistry.scene_path(VehicleRegistry.BRUISER), "base scene")
	assert_eq(AudioCatalog.engine_for(VID), AudioCatalog.engine_for(VehicleRegistry.BRUISER), "base engine sound")
