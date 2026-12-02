## T-014 loopback 2P Specials (ADR 0015 DoD) over `LoopbackHarness` (80 ms RTT, 20 ms jitter, 5 %
## drop): the Host fires each roster Special at the Guest car. On the Guest: Twin Plasma beams and
## Bass Quake rings appear (from the replicated `special_fired`), Swarm Storm rocket nodes appear in
## `ProjectileView`, HP matches the Host, and the Plasma knockback / Bass Quake launch on the Guest's
## own car re-converges within 300 ms.
extends TestCase

var _h: LoopbackHarness = null
var _host_rig: CombatRig = null
var _guest_rig: CombatRig = null


func before_each() -> void:
	tick_budget = 900
	Tuning.set_value("slowmo.impact_scale", 1.0)


func after_each() -> void:
	Tuning.set_value("slowmo.impact_scale", Tuning.config.default_value("slowmo.impact_scale"))
	SlowMoDirector.cancel(&"test")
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


func test_twin_plasma_beams_on_guest_and_knockback_reconverges() -> void:
	_setup("interceptor", 8.0)
	await await_physics_frames(40)
	var hp0: int = _host_rig.hulls[1].hp
	_press()
	assert_true(_host_rig.hulls[1].hp < hp0, "plasma hit the Guest car on the Host")
	var beams: bool = false
	for _i: int in 30:
		await await_physics_frames(1)
		beams = beams or (_guest_rig.specials[0] as TwinPlasmaSpecial).beam_count() > 0
	assert_true(beams, "Guest draws the plasma beams")
	await _assert_converged_and_hp("twin plasma")


func test_bass_quake_rings_on_guest_and_launch_reconverges() -> void:
	_setup("bruiser", 5.0)
	await await_physics_frames(40)
	var hp0: int = _host_rig.hulls[1].hp
	_press()
	assert_true(_host_rig.hulls[1].hp < hp0, "quake hit the Guest car on the Host")
	var rings: bool = false
	for _i: int in 30:
		await await_physics_frames(1)
		rings = rings or (_guest_rig.specials[0] as BassQuakeSpecial).ring_count() > 0
	assert_true(rings, "Guest shows the shockwave rings")
	await _assert_converged_and_hp("bass quake")


func test_swarm_storm_rocket_nodes_on_guest_and_hp_matches() -> void:
	_setup("viper", 14.0)
	await await_physics_frames(40)
	var hp0: int = _host_rig.hulls[1].hp
	_press()
	var shown: int = 0
	for _i: int in 150:
		await await_physics_frames(1)
		shown = maxi(shown, _guest_rig.view.visual_count())
		if _host_rig.pool.active_count(0) == 0 and _host_rig.hulls[1].hp < hp0 and shown > 0:
			break
	assert_true(shown >= 3, "Guest shows the swarm rockets (max %d nodes)" % shown)
	assert_true(_host_rig.hulls[1].hp < hp0, "swarm hit the Guest car on the Host")
	await _assert_converged_and_hp("swarm storm")


## The Host's last hit just landed: after settling, the Guest car is back on the Host's track
## within 300 ms of each impulse, and its HP equals the Host's.
func _assert_converged_and_hp(what: String) -> void:
	await await_physics_frames(18)
	var err: float = _h.guest_error_m()
	assert_true(err < 0.5, "%s: Guest car re-converged 300 ms after the push (%.2f m)" % [what, err])
	var same: bool = false
	for _i: int in 30:
		await await_physics_frames(1)
		if _guest_rig.hulls[1].hp == _host_rig.hulls[1].hp:
			same = true
			break
	assert_true(same, "%s: Guest HP %d == Host HP %d" % [what, _guest_rig.hulls[1].hp, _host_rig.hulls[1].hp])


func _setup(shooter_id: String, gap_m: float) -> void:
	_h = LoopbackHarness.new()
	_h.vehicle_ids = [shooter_id, "prototype"]
	add_child(_h)
	# Shooter at the origin facing -Z; the Guest car `gap_m` ahead, side-on.
	_h.setup(Vector3(0.0, 1.4, 0.0), 0.0, Vector3(0.0, 1.2, -gap_m), 90.0, 40, 10, 0.05, 61)
	_host_rig = _make_rig(_h.host_world, [_h.host_car_h, _h.guest_car_h], _h.host_authority)
	_guest_rig = _make_rig(_h.guest_world, [_h.host_car_g, _h.guest_car_g], _h.guest_authority)


func _make_rig(world: Node3D, cars: Array[ChassisPhysics], auth: Node) -> CombatRig:
	var rig := CombatRig.new()
	world.add_child(rig)
	rig.setup(cars, [BoostMeter.new(Tuning.config), BoostMeter.new(Tuning.config)], [], 5, auth)
	return rig


func _press() -> void:
	_host_rig.loadouts[0].add_charges(1)
	var inp := PlayerInput.new()
	inp.special_counter = 1
	_host_rig.step_slot(0, inp, PlayerInput.new(), 1.0 / 60.0)
