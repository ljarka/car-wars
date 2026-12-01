## Authority: emit/normalize/validate, Guest guard, remote delivery with stale drop, snapshot
## writer/reader registration order + call counts, rewound_position fallbacks.
extends TestCase


class Hook:
	extends RefCounted
	var name: String
	var trace: Array[String]

	func _init(hook_name: String, shared_log: Array[String]) -> void:
		name = hook_name
		trace = shared_log

	func write(_state: SnapshotState) -> void:
		trace.append("w:" + name)

	func read(_playout: SnapshotState, _newest: SnapshotState) -> void:
		trace.append("r:" + name)


var _authority: Node


func before_each() -> void:
	_authority = get_node("/root/Authority")
	_authority.call("reset")


func after_each() -> void:
	_authority.call("reset")


func test_emit_normalizes_and_stamps_envelope() -> void:
	var got: Array[Dictionary] = []
	var envelopes: Array[Dictionary] = []
	var on_event: Callable = func(_k: StringName, d: Dictionary) -> void: got.append(d)
	var on_env: Callable = func(e: Dictionary) -> void: envelopes.append(e)
	_authority.connect("sim_event", on_event)
	_authority.connect("envelope_emitted", on_env)
	_authority.set("tick_source", func() -> int: return 77)
	_authority.call("begin_match", "abc")
	var ok: bool = _authority.call("emit", &"boost_denied", {"player_slot": 1.0})
	_authority.call("emit", &"special_denied", {"player_slot": 0})
	_authority.disconnect("sim_event", on_event)
	_authority.disconnect("envelope_emitted", on_env)
	assert_true(ok, "emit accepted")
	assert_eq(got[0]["player_slot"], 1, "listener gets an int, not the float that was passed")
	assert_eq(envelopes.size(), 2, "two envelopes")
	assert_eq(envelopes[1]["event_seq"], 2, "event_seq is monotonic")
	assert_eq(envelopes[0]["sim_tick"], 77, "sim_tick from tick_source")
	assert_eq(envelopes[0]["match_id"], "abc", "match id")


func test_invalid_emit_is_rejected() -> void:
	TestLog.expect_errors_begin()
	var ok: bool = _authority.call("emit", &"hit_confirmed", {"target": 1})
	TestLog.expect_errors_end(1)
	assert_false(ok, "missing fields -> rejected")
	assert_eq(_authority.get("event_seq"), 0, "no sequence number consumed")


func test_guest_cannot_emit_or_mutate() -> void:
	_authority.set("is_authority", false)
	TestLog.expect_errors_begin()
	var emitted: bool = _authority.call("emit", &"boost_denied", {"player_slot": 0})
	var allowed: bool = _authority.call("require", &"apply_damage")
	TestLog.expect_errors_end(2)
	assert_false(emitted, "Guest emit refused")
	assert_false(allowed, "Guest mutation guard returns false")


func test_remote_delivery_drops_stale_events() -> void:
	_authority.set("is_authority", false)
	_authority.call("begin_match", "m1")
	var kinds: Array[StringName] = []
	var stale: Array[Dictionary] = []
	var on_event: Callable = func(k: StringName, _d: Dictionary) -> void: kinds.append(k)
	var on_stale: Callable = func(e: Dictionary) -> void: stale.append(e)
	_authority.connect("sim_event", on_event)
	_authority.connect("stale_event_dropped", on_stale)
	var wire: Dictionary = {"match_id": "m1", "event_seq": 1.0, "sim_tick": 10.0,
		"kind": "boost_denied", "data": {"player_slot": 0.0}}
	assert_true(_authority.call("deliver_remote", wire) as bool, "fresh event delivered")
	assert_false(_authority.call("deliver_remote", wire) as bool, "same seq is stale")
	var other: Dictionary = wire.duplicate(true)
	other["match_id"] = "m0"
	other["event_seq"] = 5.0
	assert_false(_authority.call("deliver_remote", other) as bool, "foreign match dropped")
	# Guest delivers own-car events immediately and world events at the playhead (T-010):
	# an older seq arriving after a newer one is still delivered exactly once.
	var newer: Dictionary = wire.duplicate(true)
	newer["event_seq"] = 4.0
	var older: Dictionary = wire.duplicate(true)
	older["event_seq"] = 3.0
	assert_true(_authority.call("deliver_remote", newer) as bool, "newer seq delivered")
	assert_true(_authority.call("deliver_remote", older) as bool, "delayed older seq delivered")
	assert_false(_authority.call("deliver_remote", older) as bool, "older seq only once")
	var ancient: Dictionary = wire.duplicate(true)
	ancient["event_seq"] = 400.0
	assert_true(_authority.call("deliver_remote", ancient) as bool, "far newer seq delivered")
	older["event_seq"] = 2.0
	assert_false(_authority.call("deliver_remote", older) as bool, "seq beyond the window dropped")
	_authority.disconnect("sim_event", on_event)
	_authority.disconnect("stale_event_dropped", on_stale)
	assert_eq(kinds.size(), 4, "four deliveries")
	assert_eq(stale.size(), 4, "four stale drops reported")


func test_snapshot_writer_reader_order_and_counts() -> void:
	var calls: Array[String] = []
	var a: Hook = Hook.new("a", calls)
	var b: Hook = Hook.new("b", calls)
	_authority.call("register_snapshot_writer", a.write)
	_authority.call("register_snapshot_writer", b.write)
	_authority.call("register_snapshot_writer", a.write)
	_authority.call("register_snapshot_reader", b.read)
	_authority.call("register_snapshot_reader", a.read)
	var state: SnapshotState = SnapshotState.new()
	assert_eq(_authority.call("collect_snapshot", state), 2, "duplicate writer ignored")
	assert_eq(_authority.call("apply_snapshot", state, state.copy()), 2, "two readers")
	assert_eq(calls, ["w:a", "w:b", "r:b", "r:a"] as Array[String], "registration order")
	_authority.call("unregister_snapshot_writer", a.write)
	b = null
	assert_eq(_authority.call("collect_snapshot", state), 0, "unregistered + freed hooks pruned")
	assert_eq(_authority.call("apply_snapshot", state, state), 1, "freed reader pruned")


func test_rewound_position_fallbacks() -> void:
	assert_eq(_authority.call("rewound_position", 0, 100.0), Vector3.ZERO, "no source -> zero")
	_authority.call("set_position_source", 1, func() -> Vector3: return Vector3(1, 2, 3))
	assert_eq(_authority.call("rewound_position", 1, 100.0), Vector3(1, 2, 3), "current position")
	_authority.call("set_history_provider",
		func(slot: int, ms: float) -> Vector3: return Vector3(slot, ms, 0))
	assert_eq(_authority.call("rewound_position", 1, 50.0), Vector3(1, 50, 0), "history provider")


func test_snapshot_state_copy_and_flags() -> void:
	var s: SnapshotState = SnapshotState.new()
	s.set_flag(1, SnapshotState.Flag.GRABBED_IN_COMPACTOR, true)
	s.cars[0].hp = 120
	for i: int in SnapshotState.MAX_PROJECTILES:
		assert_true(s.add_projectile(SnapshotState.Projectile.new()), "projectile %d fits" % i)
	assert_false(s.add_projectile(SnapshotState.Projectile.new()), "17th projectile refused")
	var c: SnapshotState = s.copy()
	c.cars[0].hp = 1
	assert_true(c.has_flag(1, SnapshotState.Flag.GRABBED_IN_COMPACTOR), "flag copied")
	assert_eq(s.cars[0].hp, 120, "copy is deep")
	assert_eq(c.projectiles.size(), SnapshotState.MAX_PROJECTILES, "projectiles copied")
