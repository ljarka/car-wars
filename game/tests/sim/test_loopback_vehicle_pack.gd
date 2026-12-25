## Vehicle packs in 2P over loopback (T-027c, ADR 0023 item 6): the Host picks a pack the Guest
## lacks; the Guest plays it on the base car's visual when the download fails, on the pack's own
## model once it is installed; both simulate it identically; mismatches and malformed specs are
## rejected. Both peers share one process, so "the Guest lacks it" = an empty `packs.packs_root`.
extends TestCase

const PACK: String = "pack.buggy"
const ALIAS: String = "pack.buggy@peer"
const GUEST_ROOT: String = PackFixture.ROOT + "/guest"
const FAKE_LIBRARY: String = "res://tests/support/fake_vehicle_library.gd"

var _pair: Array[MatchTransport] = []
var _host_ms: MatchSession = null
var _guest_ms: MatchSession = null
var _library: VehicleLibrary = null
var _zip: String = ""
var _starts: Array[Dictionary] = []
var _rejects: Array[String] = []
var _harness: LoopbackHarness = null


func before_each() -> void:
	tick_budget = 1200
	PackFixture.cleanup()
	_starts.clear()
	_rejects.clear()
	var src: String = PackFixture.install("buggy", VehicleRegistry.BRUISER, PackFixture.KENNEY_GLB,
		_physics(), {"version": 2})
	_zip = PackFixture.ROOT.path_join("zips/buggy.zip")
	PackFixture.write_zip(_zip, {"manifest.json": FileAccess.get_file_as_bytes(src.path_join("manifest.json")),
		"model.glb": FileAccess.get_file_as_bytes(src.path_join("model.glb"))})
	assert_eq(PackInstaller.install_zip(_zip, "buggy", PackInstaller.file_sha256(_zip), PackFixture.ROOT),
		PackedStringArray(), "Host installed the pack")


func after_each() -> void:
	for ms: MatchSession in [_host_ms, _guest_ms]:
		if ms != null:
			ms.teardown()
			ms.queue_free()
	_host_ms = null
	_guest_ms = null
	if _library != null and _library.get_parent() == null:
		_library.free()  # never needed, so never added to a session
	_library = null
	for t: MatchTransport in _pair:
		t.close()
	_pair = []
	if _harness != null:
		_harness.teardown()
		_harness.queue_free()
		_harness = null
	await await_process_frames(2)
	assert_false(VehicleRegistry.has(ALIAS), "transient car removed on teardown")
	PackLoader.unload(ALIAS)
	PackFixture.cleanup()
	Authority.reset()


func _physics() -> Dictionary:
	var physics: Dictionary = PackFixture.base_physics(VehicleRegistry.BRUISER)
	physics["mass_kg"] = 2400.0
	physics["half_length_m"] = 2.0
	return physics


func _connect(fail_with: String, hold: bool = false) -> void:
	_pair = LoopbackMatchTransport.create_pair(7)
	for t: MatchTransport in _pair:
		(t as LoopbackMatchTransport).configure(20, 5, 0.0)
	(_pair[0] as LoopbackMatchTransport).connect_pair()
	_host_ms = MatchSession.new()
	_guest_ms = MatchSession.new()
	add_child(_host_ms)
	add_child(_guest_ms)
	_library = (load(FAKE_LIBRARY) as Script).new()
	_library.packs_root = GUEST_ROOT
	_library.set("zip_path", _zip)
	_library.set("fail_with", fail_with)
	_library.set("hold", hold)
	_library.set("catalog", [PackFixture.catalog_entry("buggy", _zip, 2)] as Array[Dictionary])
	_guest_ms.packs.library = _library
	_guest_ms.packs.packs_root = GUEST_ROOT
	_guest_ms.match_starting.connect(func(m: Dictionary) -> void: _starts.append(m))
	_guest_ms.rejected.connect(func(r: String) -> void: _rejects.append(r))
	_host_ms.setup(_pair[0], true, VehicleRegistry.CRUSHER, ArenaRegistry.SCRAPYARD_RING, "Host")
	_guest_ms.setup(_pair[1], false, VehicleRegistry.VIPER, ArenaRegistry.DESERT_CANYON, "Guest")
	await _pump(20)


func _pump(frames: int) -> void:
	for _i: int in frames:
		for t: MatchTransport in _pair:
			t.poll()
		await await_process_frames(1)


func _guest_view_of_host_car() -> ChassisPhysics:
	var car: ChassisPhysics = VehicleRegistry.instantiate(str(_starts[-1]["host_car"]), 0)
	add_child(car)
	return car


func _assert_pack_body(car: ChassisPhysics) -> void:
	assert_eq(car.mass, 2400.0, "pack mass")
	var shape: BoxShape3D = (car.get_node("BodyShape") as CollisionShape3D).shape as BoxShape3D
	assert_near(shape.size.z, 4.0, 0.001, "pack collider")


func test_failed_download_plays_on_the_base_visual() -> void:
	await _connect("download: failed")
	_host_ms.set_car(PACK)
	await _pump(20)
	assert_eq(_guest_ms.peer_car, PACK, "wire id")
	assert_eq(_guest_ms.packs.peer_vehicle(PACK), ALIAS, "Guest shows the stand-in")
	assert_eq(_guest_ms.packs.state, LobbyPackSync.State.FALLBACK, "download failed")
	var msg: Dictionary = _host_ms.start_match()
	await _pump(20)
	assert_eq(_rejects, [] as Array[String], "not rejected")
	assert_eq(_guest_ms.match_id, str(msg["match_id"]), "match started without the model")
	assert_eq(str(msg["host_car"]), PACK, "Host drives its own pack")
	assert_eq(str(_starts[0]["host_car"]), ALIAS, "Guest launches the stand-in")
	var car: ChassisPhysics = _guest_view_of_host_car()
	_assert_pack_body(car)
	assert_true(car.get_node("Visual/Model").find_child("wheel-front-left", true, false) != null, "base visual")
	assert_eq((car.get_node("Visual/Model") as Node).scene_file_path,
		"res://assets/generated/roster/bruiser.glb", "base car's own model")
	car.queue_free()


func test_download_shows_the_pack_model() -> void:
	await _connect("")
	_host_ms.set_car(PACK)
	await _pump(20)
	assert_eq(_guest_ms.packs.state, LobbyPackSync.State.READY, "installed in the background")
	assert_true(FileAccess.file_exists(GUEST_ROOT + "/buggy/manifest.json"), "on the Guest's disk")
	_host_ms.start_match()
	await _pump(20)
	assert_eq(str(_starts[0]["host_car"]), PACK, "Guest launches the real pack")
	var car: ChassisPhysics = _guest_view_of_host_car()
	_assert_pack_body(car)
	assert_eq((car.get_node("Visual/Model") as Node).scene_file_path, "", "pack model, not the base's")
	car.queue_free()
	_host_ms.packs.teardown()


func test_match_start_pauses_the_download_and_rematch_gets_the_model() -> void:
	await _connect("", true)
	_host_ms.set_car(PACK)
	await _pump(20)
	assert_eq(_guest_ms.packs.state, LobbyPackSync.State.DOWNLOADING, "download running")
	_host_ms.start_match()
	await _pump(20)
	assert_eq(str(_starts[0]["host_car"]), ALIAS, "the match does not wait")
	assert_eq(int(_library.get("cancels")), 1, "nothing installs during the match")
	_library.set("hold", false)
	_guest_ms.packs.resume()  # match over
	assert_eq(_guest_ms.packs.state, LobbyPackSync.State.READY, "installed after the match")
	_host_ms.vote_rematch()
	_guest_ms.vote_rematch()
	await _pump(20)
	_host_ms.start_match()
	await _pump(20)
	assert_eq(_starts.size(), 2, "rematch started")
	assert_eq(str(_starts[-1]["host_car"]), PACK, "rematch on the real model")


func test_changing_to_a_roster_car_drops_the_pack() -> void:
	await _connect("", true)
	_host_ms.set_car(PACK)
	await _pump(20)
	_host_ms.set_car(VehicleRegistry.VIPER)
	await _pump(20)
	assert_eq(_guest_ms.packs.state, LobbyPackSync.State.NONE, "no download left")
	assert_false(VehicleRegistry.has(ALIAS), "stand-in removed")
	_host_ms.start_match()
	await _pump(20)
	assert_false(_starts[0].has("pack_hash"), "roster match")


func test_never_replaces_the_pack_the_guest_drives() -> void:
	await _connect("")
	_guest_ms.set_car(PACK)
	_host_ms.packs.packs_root = GUEST_ROOT  # the Host resolves the Guest's pack as missing too
	_host_ms.packs.library = null
	await _pump(20)
	assert_eq(_guest_ms.local_car, PACK, "Guest drives its own version")
	_pair[0].send_reliable(NetCodecReliable.encode_lobby_state(PACK, PACK, ArenaRegistry.SCRAPYARD_RING,
		false, false, false, _other_version()))
	await _pump(20)
	assert_eq(int(_library.get("installs")), 0, "own pack left alone")
	assert_eq(_guest_ms.packs.peer_vehicle(PACK), ALIAS, "the opponent's version is a stand-in")


func _other_version() -> Dictionary:
	var spec: Dictionary = PeerPack.spec_of(PACK)
	spec["version"] = 3
	spec["sha256"] = "ab".repeat(32)
	spec["physics"]["mass_kg"] = 1500.0
	return spec


func test_mismatched_hash_and_malformed_spec_are_rejected() -> void:
	await _connect("download: failed")
	_host_ms.set_car(PACK)
	await _pump(20)
	var cfg: String = Tuning.config.sim_config_hash()
	for wrong: PackedStringArray in [PackedStringArray(["beef", ""]), PackedStringArray()]:
		_rejects.clear()
		_pair[0].send_reliable(NetCodecReliable.encode_match_start("1", ArenaRegistry.DESERT_CANYON,
			PACK, VehicleRegistry.VIPER, 7, {}, cfg, wrong))
		await _pump(20)
		assert_eq(_rejects, ["incompatible_vehicle_pack"] as Array[String], "pack_hash %s" % [wrong])
	assert_false(Tuning.config.in_session(), "no session after a rejected match_start")
	_rejects.clear()
	_pair[0].send_reliable(NetCodecReliable.encode_lobby_state(PACK, VehicleRegistry.VIPER,
		ArenaRegistry.DESERT_CANYON, false, false, false, {"id": "buggy"}))
	await _pump(20)
	assert_eq(_rejects, ["incompatible_vehicle_pack"] as Array[String], "malformed spec")
	assert_eq(LobbyOemHints.reject_reason_key(_rejects[0]), "LOBBY_REJECT_PACK", "clear message")


## The Guest drives its installed pack for 5 s; the Host simulates the stand-in from the spec.
func test_both_sides_simulate_the_pack_identically() -> void:
	assert_eq(PeerPack.register(PeerPack.spec_of(PACK)), ALIAS, "Host's stand-in")
	_harness = LoopbackHarness.new()
	add_child(_harness)
	_harness.vehicle_ids = ["prototype", ALIAS]
	_harness.guest_vehicle_ids = ["prototype", PACK]
	_harness.setup(Vector3(-18.0, 1.0, 0.0), 0.0, Vector3(18.0, 1.0, 0.0), 0.0, 40, 10, 0.0, 91)
	assert_eq(_harness.guest_car_h.mass, 2400.0, "Host simulates the pack's mass")
	await await_physics_frames(30)
	var worst: float = 0.0
	for tick: int in 300:
		_harness.set_guest_input(1.0, 0.45 if tick > 100 and tick < 200 else 0.0)
		await await_physics_frames(1)
		if tick >= 60:
			worst = maxf(worst, _harness.guest_session.prediction.last_pos_error)
	print("[T-027c] pack vs stand-in, 5 s: max prediction error %.3f m" % worst)
	assert_true(worst < 0.1, "same physics on both sides (worst error %.3f m)" % worst)
	assert_true(_harness.guest_car_h.linear_velocity.length() > 10.0, "it really drove")
	PackLoader.unload(ALIAS)
