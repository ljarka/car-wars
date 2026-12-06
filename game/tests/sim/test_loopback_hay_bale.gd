## Etap A loopback 2P smashable hay bale test (ADR 0015): Host car drives straight through a
## `SmashableHayBale` without slowing down, both Host and Guest present it smashed, and
## `reset_round()` revives it on both sides from `SnapshotState.intact_props_mask`.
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


func test_car_smashes_hay_bale_without_slowing_and_guest_syncs() -> void:
	var specs: Array[Dictionary] = [{"id": 0, "kind": "hay_bale", "pos": Vector3(0.0, 0.0, -14.0), "yaw_deg": 0.0}]
	_h = LoopbackHarness.new()
	add_child(_h)
	_h.setup(Vector3(0.0, 1.2, 4.0), 0.0, Vector3(40.0, 1.2, 40.0), 0.0, 40, 10, 0.05, 77)
	_host_rig = _make_rig(_h.host_world, [_h.host_car_h, _h.guest_car_h], _h.host_authority, specs)
	_guest_rig = _make_rig(_h.guest_world, [_h.host_car_g, _h.guest_car_g], _h.guest_authority, specs)
	await await_physics_frames(20)
	var fwd := PlayerInput.new()
	fwd.throttle = 1.0
	_h.host_session.set_host_input(fwd)
	var speed_before: float = 0.0
	var smashed: bool = false
	for _i: int in 140:
		await await_physics_frames(1)
		if not _host_rig.props[0].is_presented_destroyed():
			speed_before = _h.host_car_h.linear_velocity.length()
		else:
			smashed = true
			break
	assert_true(smashed, "Host car smashed the hay bale")
	var speed_after: float = _h.host_car_h.linear_velocity.length()
	assert_true(speed_after >= speed_before * 0.95,
		"car kept speed through hay bale (before=%.2f after=%.2f)" % [speed_before, speed_after])
	var guest_smashed: bool = false
	for _i: int in 60:
		await await_physics_frames(1)
		if _guest_rig.props[0].is_presented_destroyed():
			guest_smashed = true
			break
	assert_true(guest_smashed, "Guest presented hay bale smashed")
	_host_rig.reset_round()
	var revived: bool = false
	for _i: int in 40:
		await await_physics_frames(1)
		if not _guest_rig.props[0].is_presented_destroyed():
			revived = true
			break
	assert_true(revived, "new round revived hay bale on Guest")


func _make_rig(world: Node3D, cars: Array[ChassisPhysics], auth: Node, specs: Array[Dictionary]) -> CombatRig:
	var rig := CombatRig.new()
	world.add_child(rig)
	rig.setup(cars, [BoostMeter.new(Tuning.config), BoostMeter.new(Tuning.config)], [], 5, auth, specs)
	return rig
