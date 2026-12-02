## Unit tests for NetCodec, NetCodecInput, NetCodecSnapshot, NetCodecReliable (T-008a).
## Asserts exact wire sizes from specs/networking.md §4.2 and full round-trip fidelity.
extends TestCase


func test_input_packet_sizes_and_round_trip() -> void:
	assert_eq(NetCodec.batch_size_for_hz(60), 4, "60 Hz -> 4")
	assert_eq(NetCodec.batch_size_for_hz(30), 4, "30 Hz -> 4")
	assert_eq(NetCodec.batch_size_for_hz(20), 6, "20 Hz -> 6")
	assert_eq(NetCodec.batch_size_for_hz(15), 8, "15 Hz -> 8")
	assert_eq(NetCodec.batch_size_for_hz(5), 12, "5 Hz -> clamped 12")

	var mid: int = NetCodec.match_id_hash("8f9c2a1e")
	for count: int in [1, 4, 12]:
		var batch: Array[PlayerInput] = []
		for i: int in count:
			var inp: PlayerInput = PlayerInput.new()
			inp.steer = -0.75 + 0.1 * float(i)
			inp.throttle = float((i % 3) - 1) * 0.37
			inp.fire_held = (i % 2) == 1
			inp.boost_counter = 7
			inp.special_counter = 254
			inp.weapon_cycle_counter = 19
			batch.append(inp)
		var bytes: PackedByteArray = NetCodecInput.encode(mid, 100 + count, batch)
		assert_eq(bytes.size(), 13 + 4 * count, "InputPacket size for n=%d" % count)
		assert_eq(NetCodec.packet_type(bytes), NetCodec.PacketType.INPUT, "packet_type INPUT")
		var dec: Dictionary = NetCodecInput.decode(bytes)
		assert_eq(int(dec["match_id_hash"]), mid, "match_id_hash round-trip")
		assert_eq(int(dec["newest_seq"]), 100 + count, "newest_seq round-trip")
		assert_eq(int(dec["boost_counter"]), 7, "boost_counter")
		assert_eq(int(dec["special_counter"]), 254, "special_counter")
		assert_eq(int(dec["weapon_cycle_counter"]), 19, "weapon_cycle_counter")
		var out_inputs: Array = dec["inputs"]
		assert_eq(out_inputs.size(), count, "decoded count")
		var last_out: PlayerInput = out_inputs[count - 1]
		assert_near(last_out.steer, batch[count - 1].steer, 0.002, "steer permille accuracy")
		assert_near(last_out.throttle, batch[count - 1].throttle, 0.006, "throttle")
		assert_eq(last_out.fire_held, batch[count - 1].fire_held, "fire_held")

	assert_eq(NetCodecInput.decode(PackedByteArray()), {}, "empty bytes rejected")
	assert_eq(NetCodecInput.decode(PackedByteArray([0x02, 0, 0, 0])), {}, "wrong type rejected")


func test_snapshot_packet_sizes_and_round_trip() -> void:
	var s: SnapshotState = SnapshotState.new()
	s.match_id_hash = NetCodec.match_id_hash("deadbeef")
	s.snapshot_seq = 42
	s.sim_tick = 1234
	s.last_input_seq = 1230
	s.round_time_ms = 45670
	s.match_phase = 2
	s.round_index = 1
	s.time_scale_percent = 35
	s.intact_props_mask = 0x0000123456789ABC
	s.active_pickups_mask = 0xBEEF
	s.cars[0].position = Vector3(12.5, 1.25, -8.75)
	s.cars[0].rotation = Quaternion(Vector3.UP, 0.7).normalized()
	s.cars[0].linear_velocity = Vector3(14.2, -0.5, -22.8)
	s.cars[0].angular_velocity = Vector3(0.25, -1.5, 0.75)
	s.cars[0].hp = 95
	s.cars[0].boost_meter = 72
	s.cars[0].standard_weapon_id = 3
	s.cars[0].standard_ammo = 18
	s.cars[0].special_ammo = 2
	s.cars[0].inv_weapon_ids = PackedInt32Array([1, 3, 4])
	s.cars[0].inv_ammos = PackedInt32Array([40, 18, 6])
	s.set_flag(0, SnapshotState.Flag.BOOSTING, true)
	s.set_flag(0, SnapshotState.Flag.EXTERNAL_IMPULSE, true)
	s.cars[0].steer_visual = -64

	var empty_bytes: PackedByteArray = NetCodecSnapshot.encode(s)
	assert_eq(empty_bytes.size(), 127, "0 projectiles -> 127 B")

	for i: int in SnapshotState.MAX_PROJECTILES:
		var p: SnapshotState.Projectile = SnapshotState.Projectile.new()
		p.id = 100 + i
		p.type = i % 5
		p.position = Vector3(float(i), 2.0, -float(i) * 1.5)
		p.yaw = -2.5 + 0.3 * float(i)
		p.pitch = 0.4 - 0.05 * float(i)
		assert_true(s.add_projectile(p), "add projectile %d" % i)

	var full_bytes: PackedByteArray = NetCodecSnapshot.encode(s)
	assert_eq(full_bytes.size(), 431, "16 projectiles -> 431 B")
	assert_eq(NetCodec.packet_type(full_bytes), NetCodec.PacketType.SNAPSHOT, "SNAPSHOT prefix")

	var dec: SnapshotState = NetCodecSnapshot.decode(full_bytes)
	assert_true(dec != null, "snapshot decodes")
	assert_eq(dec.match_id_hash, s.match_id_hash, "match_id_hash")
	assert_eq(dec.snapshot_seq, 42, "snapshot_seq")
	assert_eq(dec.sim_tick, 1234, "sim_tick")
	assert_eq(dec.last_input_seq, 1230, "last_input_seq")
	assert_eq(dec.round_time_ms, 45670, "round_time_ms (10 ms resolution)")
	assert_eq(dec.time_scale_percent, 35, "time_scale_percent")
	assert_eq(dec.intact_props_mask, s.intact_props_mask, "u64 intact_props_mask")
	assert_eq(dec.active_pickups_mask, s.active_pickups_mask, "u16 active_pickups_mask")
	assert_near(dec.cars[0].position.distance_to(s.cars[0].position), 0.0, 0.001, "car0 pos")
	assert_near(absf(dec.cars[0].rotation.dot(s.cars[0].rotation)), 1.0, 0.001, "car0 quat")
	assert_near(dec.cars[0].linear_velocity.distance_to(s.cars[0].linear_velocity), 0.0, 0.02, "vel")
	assert_near(dec.cars[0].angular_velocity.distance_to(s.cars[0].angular_velocity), 0.0, 0.005, "ang")
	assert_eq(dec.cars[0].hp, 95, "hp")
	assert_eq(dec.cars[0].boost_meter, 72, "boost_meter")
	assert_eq(dec.cars[0].inv_weapon_ids, PackedInt32Array([1, 3, 4]), "inv_weapon_ids")
	assert_eq(dec.cars[0].inv_ammos, PackedInt32Array([40, 18, 6]), "inv_ammos")
	assert_eq(dec.cars[0].steer_visual, -64, "steer_visual")
	assert_true(dec.has_flag(0, SnapshotState.Flag.BOOSTING), "BOOSTING flag")
	assert_true(dec.has_flag(0, SnapshotState.Flag.EXTERNAL_IMPULSE), "EXTERNAL_IMPULSE flag")
	assert_eq(dec.projectiles.size(), 16, "16 projectiles decoded")
	assert_eq(dec.projectiles[5].id, 105, "proj 5 id")
	assert_near(dec.projectiles[5].yaw, s.projectiles[5].yaw, 0.001, "proj 5 yaw")
	assert_near(dec.projectiles[5].pitch, s.projectiles[5].pitch, 0.001, "proj 5 pitch")
	assert_true(NetCodecSnapshot.decode(full_bytes.slice(0, 50)) == null, "truncated rejected")


func test_reliable_json_ping_pong_combat_event_and_size_cap() -> void:
	var ping_bytes: PackedByteArray = NetCodecReliable.encode_ping(9, 12345)
	assert_eq(ping_bytes[0], NetCodec.PacketType.RELIABLE_JSON, "0x10 prefix")
	var ping: Dictionary = NetCodecReliable.decode_message(ping_bytes)
	assert_eq(str(ping["type"]), "ping", "ping type")
	assert_eq(ping["seq"], 9, "ping seq int")
	assert_eq(ping["ts_ms"], 12345, "ping ts_ms int")

	var pong: Dictionary = NetCodecReliable.decode_message(NetCodecReliable.encode_pong(9, 12345))
	assert_eq(str(pong["type"]), "pong", "pong type")

	var env: Dictionary = SimEventSchema.make_envelope("8f9c2a1e", 3, 500, &"hit_confirmed", {
		"target": 1, "dmg": 20, "hp_after": 80, "pos": Vector3(3.25, 0.5, -7.5), "source": "ram",
	})
	var ev_bytes: PackedByteArray = NetCodecReliable.encode_combat_event(env)
	var dec_msg: Dictionary = NetCodecReliable.decode_message(ev_bytes)
	var dec_env: Dictionary = NetCodecReliable.decode_combat_event(dec_msg)
	assert_eq(dec_env["match_id"], "8f9c2a1e", "match_id")
	assert_eq(dec_env["event_seq"], 3, "event_seq int")
	assert_eq(dec_env["sim_tick"], 500, "sim_tick int")
	assert_true(dec_env["data"]["pos"] is Vector3, "vec3 restored")
	assert_eq(dec_env["data"]["pos"], Vector3(3.25, 0.5, -7.5), "vec3 exact")
	assert_eq(typeof(dec_env["data"]["dmg"]), TYPE_INT, "dmg is int")

	TestLog.expect_errors_begin()
	var huge: PackedByteArray = NetCodecReliable.encode_message("blob", {"pad": "x".repeat(30500)})
	TestLog.expect_errors_end(1)
	assert_true(huge.is_empty(), "oversized > 30 000 B frame rejected")

	var invalid_ping: PackedByteArray = PackedByteArray([NetCodec.PacketType.RELIABLE_JSON])
	invalid_ping.append_array("{\"type\":\"ping\",\"seq\":\"nope\",\"ts_ms\":1}".to_utf8_buffer())
	assert_eq(NetCodecReliable.decode_message(invalid_ping), {}, "ping requires numeric seq")

	var invalid_pong: PackedByteArray = PackedByteArray([NetCodec.PacketType.RELIABLE_JSON])
	invalid_pong.append_array("{\"type\":\"pong\",\"seq\":2,\"ts_ms\":-1}".to_utf8_buffer())
	assert_eq(NetCodecReliable.decode_message(invalid_pong), {}, "pong rejects negative ts_ms")
