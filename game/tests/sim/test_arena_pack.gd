## Tests downloadable arena packs (T-056a): manifest validation, archive whitelist (rejects `.gd` /
## traversal), SHA-256 ZIP install/uninstall, dynamic `ArenaRegistry` (`ids(false)` hides packs in
## 2P), `PackArena` runtime `.glb` scenery batching, and driving a car on the installed pack arena.
extends TestCase

const TMP_ROOT: String = "user://test_arena_packs_t056a"
const SAMPLE_GLB: String = "res://assets/generated/warsaw_kit/bench.glb"


func _cleanup() -> void:
	ArenaPackLoader.unload("pack.test_alpine")
	PackInstaller.remove_tree(TMP_ROOT)


func test_manifest_parse_valid_and_invalid() -> void:
	var ok_res: Dictionary = ArenaPackManifest.parse(JSON.stringify({
		"format": 1, "id": "alpine_ring", "name": "Alpine Ring", "version": 2,
		"palette": "farm", "missions_only": true, "description": "Mountain loop",
	}))
	assert_eq((ok_res["problems"] as PackedStringArray).size(), 0, "valid manifest parses")
	var m: ArenaPackManifest = ok_res["manifest"] as ArenaPackManifest
	assert_eq(m.arena_id, "pack.alpine_ring", "arena_id prefixed with pack.")
	assert_eq(m.palette_path(), ArenaPackManifest.PALETTES["farm"], "farm palette resolves")
	assert_true(m.missions_only, "missions_only preserved")
	var bad_res: Dictionary = ArenaPackManifest.parse(JSON.stringify({
		"format": 99, "id": "Bad-Id!", "name": "", "version": 0, "palette": "mars",
	}))
	assert_true((bad_res["problems"] as PackedStringArray).size() >= 4, "bad manifest reports all errors")


func test_archive_whitelist_and_rejects_scripts() -> void:
	assert_true(ArenaPackArchive.is_allowed_entry("manifest.json"), "manifest allowed")
	assert_true(ArenaPackArchive.is_allowed_entry("layout.json"), "layout allowed")
	assert_true(ArenaPackArchive.is_allowed_entry("missions.json"), "missions allowed")
	assert_true(ArenaPackArchive.is_allowed_entry("assets/prop.glb"), "assets glb allowed")
	assert_false(ArenaPackArchive.is_allowed_entry("evil.gd"), "gd script rejected")
	assert_false(ArenaPackArchive.is_allowed_entry("patch.pck"), "pck rejected")
	assert_false(ArenaPackArchive.is_allowed_entry("../escape.json"), "path traversal rejected")
	assert_false(ArenaPackArchive.is_allowed_entry("assets/sub/a.glb"), "nested folder rejected")
	_cleanup()
	DirAccess.make_dir_recursive_absolute(TMP_ROOT)
	var bad_zip: String = TMP_ROOT.path_join("bad.zip")
	var zp := ZIPPacker.new()
	assert_eq(zp.open(bad_zip), OK, "create bad zip")
	zp.start_file("manifest.json")
	zp.write_file("{}".to_utf8_buffer())
	zp.close_file()
	zp.start_file("layout.json")
	zp.write_file("{}".to_utf8_buffer())
	zp.close_file()
	zp.start_file("evil.gd")
	zp.write_file("extends Node".to_utf8_buffer())
	zp.close_file()
	zp.close()
	var dest: String = TMP_ROOT.path_join("extracted")
	var probs: PackedStringArray = ArenaPackArchive.extract(bad_zip, dest)
	assert_true(probs.size() > 0, "zip with .gd rejected")
	assert_false(DirAccess.dir_exists_absolute(dest), "nothing written on rejected zip")
	_cleanup()


func test_install_zip_runtime_glb_scenery_and_drive() -> void:
	_cleanup()
	DirAccess.make_dir_recursive_absolute(TMP_ROOT)
	var base_layout: Dictionary = ArenaRegistry.load_layout(ArenaRegistry.DESERT_CANYON).duplicate(true)
	base_layout["id"] = "arena:pack.test_alpine"
	var sc: Array = base_layout.get("scenery", []) as Array
	sc.append({"scene": "pack://assets/bench.glb", "pos": [8.0, 0.0, 8.0], "yaw_deg": 0.0})
	sc.append({"scene": "pack://assets/bench.glb", "pos": [-8.0, 0.0, 8.0], "yaw_deg": 90.0})
	base_layout["scenery"] = sc
	var manifest_json: String = JSON.stringify({
		"format": 1, "id": "test_alpine", "name": "Alpine Ring", "version": 1, "palette": "farm",
	})
	var glb_bytes: PackedByteArray = FileAccess.get_file_as_bytes(SAMPLE_GLB)
	assert_true(glb_bytes.size() > 100, "sample glb loaded")
	var zip_path: String = TMP_ROOT.path_join("test_alpine-v1.zip")
	var zp := ZIPPacker.new()
	assert_eq(zp.open(zip_path), OK, "create pack zip")
	zp.start_file("manifest.json")
	zp.write_file(manifest_json.to_utf8_buffer())
	zp.close_file()
	zp.start_file("layout.json")
	zp.write_file(JSON.stringify(base_layout).to_utf8_buffer())
	zp.close_file()
	zp.start_file("assets/bench.glb")
	zp.write_file(glb_bytes)
	zp.close_file()
	zp.close()
	var sha: String = PackInstaller.file_sha256(zip_path)
	var probs: PackedStringArray = ArenaPackInstaller.install_zip(zip_path, "test_alpine", sha, TMP_ROOT)
	assert_eq(probs.size(), 0, "pack installs cleanly: %s" % str(probs))
	assert_true(ArenaRegistry.has("pack.test_alpine"), "registered in ArenaRegistry")
	assert_true(ArenaRegistry.is_pack("pack.test_alpine"), "marked as pack")
	assert_true(ArenaRegistry.ids(true).has("pack.test_alpine"), "visible in solo ArenaRegistry.ids()")
	assert_false(ArenaRegistry.ids(false).has("pack.test_alpine"), "hidden in 2P ArenaRegistry.ids(false)")
	assert_eq(ArenaPackInstaller.installed_version("test_alpine", TMP_ROOT), 1, "version 1 installed")
	var arena: PackArena = ArenaRegistry.instantiate("pack.test_alpine") as PackArena
	assert_true(arena != null, "instantiates as PackArena")
	add_child(arena)
	assert_true(arena.arena_root != null, "arena_root built")
	var scenery_node: Node = arena.arena_root.get_node_or_null("Scenery")
	assert_true(scenery_node != null, "Scenery node exists")
	var batched_bench: bool = false
	for ch: Node in scenery_node.get_children():
		if ch is MultiMeshInstance3D and ch.name.contains("bench"):
			batched_bench = true
	assert_true(batched_bench, "pack://assets/bench.glb batched into MultiMeshInstance3D")
	var car: ChassisPhysics = VehicleRegistry.instantiate(VehicleRegistry.PROTOTYPE, 0)
	car.transform = ArenaBuilder.spawn_points(arena.layout)[0]
	add_child(car)
	var start_pos: Vector3 = car.global_position
	var inp := PlayerInput.new()
	inp.throttle = 1.0
	for _f: int in 90:
		car.set_input(inp)
		await get_tree().physics_frame
	assert_true(start_pos.distance_to(car.global_position) > 4.0, "car drives on pack arena")
	car.queue_free()
	arena.queue_free()
	assert_true(ArenaPackInstaller.uninstall("pack.test_alpine", TMP_ROOT), "uninstall succeeds")
	assert_false(ArenaRegistry.has("pack.test_alpine"), "unregistered after uninstall")
	_cleanup()
