## T-015 loopback 2P props (ADR 0015 DoD) over `LoopbackHarness` (80 ms RTT, 20 ms jitter, 5 %
## drop) with Desert Canyon's real prop list plus a guardrail: Guest prop nodes hide when the Host
## blows a barrel chain or breaks a rail, the snapshot bitmask never resurrects a prop the event
## already destroyed (an older snapshot arriving late), and a new round revives everything.
extends TestCase

var _h: LoopbackHarness = null
var _host_rig: CombatRig = null
var _guest_rig: CombatRig = null


func before_each() -> void:
	tick_budget = 900


func after_each() -> void:
	for rig: CombatRig in [_host_rig, _guest_rig]:
		if rig != null and is_instance_valid(rig):
			rig.teardown()
			rig.queue_free()
	_host_rig = null
	_guest_rig = null
	if _h != null:
		_h.teardown()
		_h.queue_free()
		_h = null
	SlowMoDirector.cancel(&"test")
	Authority.reset()


func test_guest_hides_destroyed_props_and_new_round_revives() -> void:
	var specs: Array[Dictionary] = ArenaBuilder.prop_specs(ArenaRegistry.load_layout(ArenaRegistry.DESERT_CANYON))
	var rail_id: int = specs.size()
	specs.append({"id": rail_id, "kind": "guardrail", "pos": Vector3(30.0, 0.0, 30.0), "yaw_deg": 0.0, "length_m": 6.0})
	_setup(specs)
	await await_physics_frames(30)
	assert_eq(_guest_rig.props.size(), specs.size(), "Guest built the same props")
	_host_rig.props[0].apply_prop_damage(999, "test")  # first barrel cluster (3 barrels)
	_host_rig.props[rail_id].apply_prop_damage(999, "test")
	var hidden: bool = false
	for _i: int in 60:
		await await_physics_frames(1)
		hidden = _guest_rig.props[0].is_presented_destroyed() and _guest_rig.props[1].is_presented_destroyed() \
				and _guest_rig.props[2].is_presented_destroyed() and _guest_rig.props[rail_id].is_presented_destroyed()
		if hidden:
			break
	assert_true(hidden, "Guest hid the barrel chain and the broken rail")
	assert_false(_guest_rig.props[3].is_presented_destroyed(), "other cluster still standing on the Guest")
	var stayed: bool = true
	for _i: int in 40:
		await await_physics_frames(1)
		stayed = stayed and _guest_rig.props[0].is_presented_destroyed()
	assert_true(stayed, "never resurrected during the round")
	_host_rig.reset_round()
	var back: bool = false
	for _i: int in 40:
		await await_physics_frames(1)
		back = not _guest_rig.props[0].is_presented_destroyed() and not _guest_rig.props[rail_id].is_presented_destroyed()
		if back:
			break
	assert_true(back, "new round: Guest props revived from the snapshot mask")


func test_late_older_snapshot_never_resurrects_an_event_destroyed_prop() -> void:
	_setup([{"id": 0, "kind": "fuel_barrel", "pos": Vector3(30.0, 0.0, 0.0)}])
	await await_physics_frames(20)
	var prop: DestructibleProp = _guest_rig.props[0]
	var older := SnapshotState.new()
	older.sim_tick = 100
	older.intact_props_mask = 1
	prop.call("_read_snapshot", older, older)
	_h.guest_authority.sim_event.emit(&"prop_destroyed", {"prop_id": 0, "kind": "fuel_barrel", "pos": prop.global_position})
	assert_true(prop.is_presented_destroyed(), "event blew the prop on the Guest")
	prop.call("_read_snapshot", older, older)  # a snapshot no newer than the event's
	assert_true(prop.is_presented_destroyed(), "older intact snapshot ignored")
	var reset := SnapshotState.new()
	reset.sim_tick = 400
	reset.intact_props_mask = 1
	prop.call("_read_snapshot", reset, reset)
	assert_false(prop.is_presented_destroyed(), "a newer intact snapshot (new round) revives it")


func _setup(specs: Array[Dictionary]) -> void:
	_h = LoopbackHarness.new()
	add_child(_h)
	_h.setup(Vector3(-50.0, 1.2, 40.0), 0.0, Vector3(50.0, 1.2, 40.0), 0.0, 40, 10, 0.05, 71)
	_host_rig = _make_rig(_h.host_world, [_h.host_car_h, _h.guest_car_h], _h.host_authority, specs)
	_guest_rig = _make_rig(_h.guest_world, [_h.host_car_g, _h.guest_car_g], _h.guest_authority, specs)


func _make_rig(world: Node3D, cars: Array[ChassisPhysics], auth: Node, specs: Array[Dictionary]) -> CombatRig:
	var rig := CombatRig.new()
	world.add_child(rig)
	rig.setup(cars, [BoostMeter.new(Tuning.config), BoostMeter.new(Tuning.config)], [], 5, auth, specs)
	return rig
