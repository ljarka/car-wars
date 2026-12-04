## Unit tests for the T-022 reliable control-message guards (specs/networking.md §4.1):
## `hello` / `match_start` / `lobby_state` / `reject` validation + type normalization, non-zero
## hex `match_id`, and the 30 000 B frame cap. Stale `event_seq` / wrong-`match_id` snapshot
## drops are asserted end-to-end in `tests/sim/test_multiplayer_match.gd`.
extends TestCase


func test_hello_round_trip_and_rejects_malformed() -> void:
	var bytes: PackedByteArray = NetCodecReliable.encode_hello("0.3.0", "Driver", "schema_aa", "defaults_bb")
	var msg: Dictionary = NetCodecReliable.decode_message(bytes)
	assert_eq(str(msg["type"]), "hello", "type preserved")
	assert_eq(msg["protocol_version"], NetCodecReliable.PROTOCOL_VERSION, "protocol_version is int")
	assert_eq(str(msg["sim_schema_hash"]), "schema_aa", "schema hash preserved")
	assert_eq(str(msg["sim_defaults_hash"]), "defaults_bb", "defaults hash preserved")
	# Missing hash / non-numeric protocol -> rejected.
	var bad: PackedByteArray = NetCodecReliable.encode_message("hello",
		{"protocol_version": 1, "app": "0.3.0", "name": "x", "sim_schema_hash": "a"})
	assert_true(NetCodecReliable.decode_message(bad).is_empty(), "hello without defaults hash rejected")
	var bad2: PackedByteArray = NetCodecReliable.encode_message("hello",
		{"protocol_version": "one", "app": "a", "name": "n", "sim_schema_hash": "s", "sim_defaults_hash": "d"})
	assert_true(NetCodecReliable.decode_message(bad2).is_empty(), "non-numeric protocol rejected")


func test_match_start_round_trip_types_and_guards() -> void:
	var diff: Dictionary = {"driving.boost_meter_max": 40.0, "weapons.compactor_damage": 58.0}
	var bytes: PackedByteArray = NetCodecReliable.encode_match_start("8f9c2a1e", "rooftop_helipad",
		"interceptor", "bruiser", 918273, diff, "config_cc")
	var msg: Dictionary = NetCodecReliable.decode_message(bytes)
	assert_eq(str(msg["type"]), "match_start", "type preserved")
	assert_eq(msg["seed"], 918273, "seed normalized to int")
	assert_eq(msg["tuning_diff"], diff, "tuning_diff survives full-precision round trip")
	assert_eq(str(msg["arena"]), "rooftop_helipad", "arena preserved")
	assert_eq(str(msg["sim_config_hash"]), "config_cc", "session hash preserved")
	for bad_id: String in ["", "0", "zzzz", "123456789"]:
		var b: PackedByteArray = NetCodecReliable.encode_match_start(bad_id, "a", "h", "g", 1, {}, "c")
		assert_true(NetCodecReliable.decode_message(b).is_empty(), "match_id '%s' rejected" % bad_id)
	var no_diff: PackedByteArray = NetCodecReliable.encode_message("match_start",
		{"match_id": "abcd1234", "arena": "a", "host_car": "h", "guest_car": "g",
			"seed": 1, "sim_config_hash": "c"})
	assert_true(NetCodecReliable.decode_message(no_diff).is_empty(), "match_start without tuning_diff rejected")


func test_lobby_state_and_reject() -> void:
	var ls: Dictionary = NetCodecReliable.decode_message(NetCodecReliable.encode_lobby_state(
		"crusher", "viper", "desert_canyon", true, false))
	assert_eq(str(ls["host_car"]), "crusher", "host_car preserved")
	assert_eq(ls["host_ready"], true, "host_ready stays bool")
	assert_eq(ls["guest_ready"], false, "guest_ready stays bool")
	var bad: PackedByteArray = NetCodecReliable.encode_message("lobby_state",
		{"host_car": "c", "guest_car": "v", "arena": "d", "host_ready": 1, "guest_ready": false})
	assert_true(NetCodecReliable.decode_message(bad).is_empty(), "int ready flag rejected")
	var rj: Dictionary = NetCodecReliable.decode_message(
		NetCodecReliable.encode_reject("incompatible_session_tuning"))
	assert_eq(str(rj["reason"]), "incompatible_session_tuning", "reject reason preserved")
	assert_true(NetCodecReliable.decode_message(
		NetCodecReliable.encode_reject("")).is_empty(), "empty reject reason rejected")
	assert_true(NetCodecReliable.REJECT_REASONS.has("incompatible_protocol"), "protocol reason listed")


func test_random_match_id_is_nonzero_hex_and_fresh() -> void:
	var seen: Dictionary = {}
	for i: int in 50:
		var id: String = NetCodecReliable.random_match_id()
		assert_true(NetCodecReliable.match_id_valid(id), "generated id valid: %s" % id)
		assert_true(id != "0", "never zero")
		seen[id] = true
	assert_true(seen.size() > 40, "ids are fresh (got %d unique of 50)" % seen.size())


func test_oversized_frame_is_refused() -> void:
	var big: Dictionary = {}
	for i: int in 4000:
		big["key_%d" % i] = "0123456789"
	TestLog.expect_errors_begin()
	var bytes: PackedByteArray = NetCodecReliable.encode_message("lobby_state", big)
	TestLog.expect_errors_end(1)
	assert_true(bytes.is_empty(), "encode refuses > 30 000 B")
	assert_true(NetCodecReliable.decode_message(bytes).is_empty(), "empty decode stays empty")
