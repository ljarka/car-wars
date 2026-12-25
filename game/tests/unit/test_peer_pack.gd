## 2P vehicle-pack specs (T-027c): codec round trip, size cap and malformed specs, the transient
## `pack.<id>@peer` car, the stored zip checksum, and unchanged messages for roster cars.
extends TestCase


func before_each() -> void:
	PackFixture.cleanup()


func after_each() -> void:
	PackLoader.unload("pack.buggy@peer")
	PackFixture.cleanup()


func _install_buggy() -> Dictionary:
	var zip: String = PackFixture.pack_zip("buggy", VehicleRegistry.BRUISER, PackFixture.KENNEY_GLB, 3)
	var sha: String = PackInstaller.file_sha256(zip)
	assert_eq(PackInstaller.install_zip(zip, "buggy", sha, PackFixture.ROOT), PackedStringArray(), "installs")
	var spec: Dictionary = PeerPack.spec_of("pack.buggy")
	assert_eq(str(spec["sha256"]), sha, "zip checksum kept with the pack")
	return spec


func test_spec_survives_the_wire_and_registers_a_transient_car() -> void:
	var spec: Dictionary = _install_buggy()
	var msg: Dictionary = NetCodecReliable.decode_message(NetCodecReliable.encode_lobby_state(
		"pack.buggy", "viper", "desert_canyon", true, false, false, spec))
	var alias: String = PeerPack.register(msg["pack_spec"])
	assert_eq(alias, "pack.buggy@peer", "transient id")
	assert_eq(VehicleRegistry.pack_ids(), PackedStringArray(["pack.buggy"]), "never listed in the Garage")
	assert_eq(PeerPack.sim_hash(alias), PeerPack.sim_hash("pack.buggy"), "same simulation after the wire")
	assert_eq(VehicleRegistry.special_id(alias), VehicleRegistry.special_id("pack.buggy"), "Special")
	assert_eq(VehicleRegistry.name_key(alias), "Buggy", "name")
	assert_eq(VehicleRegistry.base_id(alias), VehicleRegistry.BRUISER, "base")
	assert_true(GarageCarousel.thumbnail(alias) != null, "base car's thumbnail")
	assert_eq(PeerPack.spec_of(alias), {}, "a transient car is never offered on")


func test_hash_covers_physics_and_special() -> void:
	var spec: Dictionary = _install_buggy()
	var own: String = PeerPack.sim_hash("pack.buggy")
	var heavier: Dictionary = spec.duplicate(true)
	heavier["physics"]["mass_kg"] = float(heavier["physics"]["mass_kg"]) + 100.0
	assert_true(PeerPack.sim_hash(PeerPack.register(heavier)) != own, "mass changes the hash")
	var other: Dictionary = spec.duplicate(true)
	other["charges"] = 1
	assert_true(PeerPack.sim_hash(PeerPack.register(other)) != own, "charges change the hash")


func test_malformed_specs_are_refused() -> void:
	var good: Dictionary = _install_buggy()
	assert_true(PeerPack.parse(good) != null, "the untouched spec is fine")
	var changes: Dictionary = {"id": "../evil", "sha256": "zz", "base": "tank", "special": "spc:none",
		"charges": 99, "version": 0, "name": "x".repeat(PeerPack.MAX_SPEC_BYTES), "physics": {"mass_kg": 1.0}}
	for key: String in changes.keys():
		var bad: Dictionary = good.duplicate(true)
		bad[key] = changes[key]
		assert_eq(PeerPack.register(bad), "", "bad %s refused" % key)
		bad.erase(key)
		assert_eq(PeerPack.register(bad), "", "missing %s refused" % key)
	assert_eq(PeerPack.register(null), "", "no spec")
	assert_false(VehicleRegistry.has("pack.buggy@peer"), "nothing registered")


func test_roster_match_messages_are_unchanged() -> void:
	var lobby: Dictionary = NetCodecReliable.decode_message(NetCodecReliable.encode_lobby_state(
		"crusher", "viper", "desert_canyon", true, false))
	assert_false(lobby.has("pack_spec"), "no pack_spec for a roster car")
	var packs: LobbyPackSync = LobbyPackSync.new()
	var built: Dictionary = SessionHandshake.build_match_start("desert_canyon", "crusher", "viper", packs)
	assert_false(NetCodecReliable.decode_message(built["bytes"]).has("pack_hash"), "no pack_hash for roster cars")
	packs.free()
	var bad: PackedByteArray = NetCodecReliable.encode_match_start("1", "desert_canyon", "crusher",
		"viper", 1, {}, "x", PackedStringArray(["only one"]))
	assert_true(NetCodecReliable.decode_message(bad).is_empty(), "pack_hash must be a pair")


func test_base_visual_takes_the_pack_length() -> void:
	var spec: Dictionary = _install_buggy()
	var base_half: float = Tuning.get_float("vehicles.bruiser.half_length_m")
	spec["physics"]["half_length_m"] = 2.0
	var alias: String = PeerPack.register(spec)
	assert_eq(alias, "pack.buggy@peer", "registered")
	var base: ChassisPhysics = VehicleRegistry.instantiate(VehicleRegistry.BRUISER, 1)
	var car: ChassisPhysics = VehicleRegistry.instantiate(alias, 1)
	var ratio: float = (car.get_node("Visual/Model") as Node3D).scale.y / (base.get_node("Visual/Model") as Node3D).scale.y
	assert_near(ratio, 2.0 / base_half, 0.001, "base model resized to the pack")
	assert_true(car.get_node("Visual/Model").find_child("builtin_mg", true, false) != null, "base MG kept")
	base.free()
	car.free()
