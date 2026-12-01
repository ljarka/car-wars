## Weapon look pass loopback 2P test (ADR 0015 DoD): the Host equips the Machine Gun, fires, then
## swaps to the Auto-Cannon and fires, over the `LoopbackHarness` (80 ms RTT, 20 ms jitter, 5 %
## drop). Asserts on the Guest's scene: the Machine Gun pod sits on the Host car's `RightMount`,
## Guest `ProjectileView` draws hitscan tracers, Guest HP matches, and the Guest's gatling pod on
## `LeftMount` spins from the replicated `weapon_fired` events.
extends TestCase

var _harness: LoopbackHarness = null
var _host_rig: CombatRig = null
var _guest_rig: CombatRig = null


func before_each() -> void:
	tick_budget = 1200


func after_each() -> void:
	for rig: CombatRig in [_host_rig, _guest_rig]:
		if rig != null and is_instance_valid(rig):
			rig.teardown()
			rig.queue_free()
	_host_rig = null
	_guest_rig = null
	if _harness != null:
		_harness.teardown()
		_harness.queue_free()
		_harness = null


func test_guest_sees_machine_gun_pod_tracers_and_spinning_gatling() -> void:
	_harness = LoopbackHarness.new()
	add_child(_harness)
	# Host car faces the Guest car (yaw 90 deg turns -Z toward +X) so the hitscan rays land.
	_harness.setup(Vector3(-10.0, 1.0, 0.0), -90.0, Vector3(10.0, 1.0, 0.0), 90.0, 40, 10, 0.05, 7)
	for car: ChassisPhysics in [_harness.host_car_h, _harness.guest_car_h, _harness.host_car_g,
			_harness.guest_car_g]:
		ChassisFixture.add_weapon_mounts(car)
	_host_rig = _make_rig(_harness.host_world, _harness.host_car_h, _harness.guest_car_h,
			_harness.host_authority)
	_guest_rig = _make_rig(_harness.guest_world, _harness.host_car_g, _harness.guest_car_g,
			_harness.guest_authority)
	await await_physics_frames(20)

	_host_rig.loadouts[0].equip_standard(WeaponRegistry.MACHINE_GUN)
	var inp := PlayerInput.new()
	inp.fire_held = true
	var max_tracers: int = 0
	for i: int in 20:
		if i < 4:
			_host_rig.step_slot(0, inp, null, 1.0 / 60.0)
		await await_physics_frames(1)
		max_tracers = maxi(max_tracers, _guest_rig.view.tracer_count())
	var guest_lo: WeaponLoadout = _guest_rig.loadouts[0]
	assert_eq(guest_lo.standard_id, WeaponRegistry.MACHINE_GUN, "Guest loadout replicated")
	assert_true(guest_lo.pod_node() != null, "Guest shows the Machine Gun pod")
	if guest_lo.pod_node() != null:
		assert_eq(guest_lo.pod_node().get_parent().name, &"RightMount", "pod on RightMount")
	assert_true(max_tracers > 0, "Guest ProjectileView drew Machine Gun tracers")
	await await_physics_frames(15)
	assert_true(_host_rig.hulls[1].hp < _host_rig.hulls[1].max_hp, "Machine Gun damaged Guest")
	assert_eq(_guest_rig.hulls[1].hp, _host_rig.hulls[1].hp, "Guest HP matches Host")

	_host_rig.loadouts[0].equip_standard(WeaponRegistry.AUTOCANNON)
	await await_physics_frames(12)
	var spinner: PodSpinner = null
	if guest_lo.pod_node() != null:
		spinner = guest_lo.pod_node().get_node_or_null("Spinner") as PodSpinner
	assert_true(spinner != null, "Guest gatling pod has a spinner")
	_host_rig.step_slot(0, inp, null, 1.0 / 60.0)
	await await_physics_frames(10)
	if spinner != null:
		assert_true(spinner.spin_rps > 0.0, "Guest gatling spins from replicated weapon_fired")


func _make_rig(world: Node3D, car_a: ChassisPhysics, car_b: ChassisPhysics, auth: Node) -> CombatRig:
	var rig := CombatRig.new()
	world.add_child(rig)
	rig.setup([car_a, car_b], [BoostMeter.new(Tuning.config), BoostMeter.new(Tuning.config)], [],
			5, auth)
	return rig
