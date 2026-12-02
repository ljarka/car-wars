## Loopback 2P blasts (ADR 0015 DoD) over `LoopbackHarness` (80 ms RTT, 20 ms jitter, 5 % drop):
## destructible props blown on the Host (with their chain) are presented on the Guest from
## `prop_destroyed` + `intact_props_mask` (collider off, others untouched) and come back on a round
## reset; a Host Bass Quake shows its shockwave rings on the Guest (`special_fired`) and the damage
## arrives through the hull snapshot.
extends TestCase

const BARREL_CLUSTER: Array[int] = [0, 1, 2]

var _h: LoopbackHarness = null
var _host_rig: CombatRig = null
var _guest_rig: CombatRig = null


func before_each() -> void:
	tick_budget = 600
	Tuning.set_value("slowmo.impact_scale", 1.0)


func after_each() -> void:
	Tuning.set_value("slowmo.impact_scale", Tuning.config.default_value("slowmo.impact_scale"))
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
	Authority.reset()


func test_guest_sees_host_prop_chain_and_round_reset() -> void:
	_setup(["prototype", "prototype"], Vector3(8.0, 1.2, 4.0), Vector3(-8.0, 1.2, 4.0))
	await await_physics_frames(30)
	assert_eq(_guest_rig.props.size(), CombatRig.SANDBOX_PROPS.size(), "Guest built the same props")
	_guest_rig.props[0].apply_prop_damage(999, "test")
	await await_physics_frames(2)
	assert_false(_guest_rig.props[0].is_presented_destroyed(), "a Guest hit never blows a prop")
	_host_rig.props[0].apply_prop_damage(999, "test")
	await await_physics_frames(60)
	for i: int in _host_rig.props.size():
		var in_chain: bool = BARREL_CLUSTER.has(i)
		assert_eq(_host_rig.props[i].destroyed, in_chain, "Host prop %d destroyed = %s" % [i, in_chain])
		assert_eq(_guest_rig.props[i].is_presented_destroyed(), in_chain,
			"Guest prop %d presented destroyed = %s" % [i, in_chain])
	var col: CollisionShape3D = _guest_rig.props[1].find_children("*", "CollisionShape3D", false, false)[0]
	assert_true(col.disabled, "Guest collider off, so the predicted car does not hit a ghost barrel")
	_host_rig.reset_round()
	await await_physics_frames(30)
	for i: int in BARREL_CLUSTER:
		assert_false(_guest_rig.props[i].is_presented_destroyed(), "Guest prop %d back after reset" % i)


func test_guest_sees_host_bass_quake() -> void:
	_setup(["bruiser", "prototype"], Vector3(0.0, 1.2, 4.0), Vector3(6.0, 1.2, 4.0))
	await await_physics_frames(30)
	var quake: BassQuakeSpecial = _guest_rig.specials[0] as BassQuakeSpecial
	assert_true(quake != null, "Guest rig has the Bruiser's Bass Quake")
	var hp_before: int = _guest_rig.hulls[1].hp
	_host_rig.loadouts[0].add_charges(1)
	var inp := PlayerInput.new()
	inp.special_counter = 1
	_host_rig.step_slot(0, inp, PlayerInput.new(), 1.0 / 60.0)
	assert_true((_host_rig.specials[0] as BassQuakeSpecial).ring_count() > 0, "Host shows the rings")
	var seen_rings: bool = false
	for _i: int in 40:
		await await_physics_frames(1)
		seen_rings = seen_rings or quake.ring_count() > 0
	assert_true(seen_rings, "Guest shows the shockwave rings from special_fired")
	assert_true(_guest_rig.hulls[1].hp < hp_before, "Guest hull took the quake damage (%d -> %d)"
		% [hp_before, _guest_rig.hulls[1].hp])


func _setup(ids: Array[String], host_pos: Vector3, guest_pos: Vector3) -> void:
	_h = LoopbackHarness.new()
	_h.vehicle_ids = ids
	add_child(_h)
	_h.setup(host_pos, 0.0, guest_pos, 0.0, 40, 10, 0.05, 23)
	_host_rig = CombatRig.new()
	_h.host_world.add_child(_host_rig)
	_host_rig.setup([_h.host_car_h, _h.guest_car_h],
			[BoostMeter.new(Tuning.config), BoostMeter.new(Tuning.config)], CombatRig.SANDBOX_PADS,
			5, _h.host_authority)
	_guest_rig = CombatRig.new()
	_h.guest_world.add_child(_guest_rig)
	_guest_rig.setup([_h.host_car_g, _h.guest_car_g],
			[BoostMeter.new(Tuning.config), BoostMeter.new(Tuning.config)], CombatRig.SANDBOX_PADS,
			5, _h.guest_authority)
