## Loopback 2P Drone Crate (T-053, ADR 0015 DoD) over `LoopbackHarness` (80 ms RTT, 20 ms jitter,
## 5 % drop): a drone pad taken on the Host turns the right car into a drone on the Guest too
## (`SnapshotState.Flag.DRONE`): the Guest's own predicted car hovers with it, the remote puppet
## and the own car both fold their wheels into rotors (`DroneRig`), the pad hides, and a Host round
## reset brings both back to cars. Fixture cars have no roster model, so each Guest car gets a bare
## `DroneRig` (no wheels) that follows the replicated flag.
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
	Authority.reset()


func test_guest_sees_both_drones_and_the_round_reset() -> void:
	_setup()
	await await_physics_frames(30)
	var pad: int = _drone_pad_index()
	assert_true(pad >= 0, "sandbox has a drone pad")
	assert_true(_host_rig.pickups.consume_pickup(pad, 1), "Host: Guest's car takes the drone crate")
	await await_physics_frames(90)
	assert_true(_h.guest_car_h.hovering, "Host: Guest's car is a drone")
	assert_true(_h.guest_car_g.hovering, "Guest: own predicted car is a drone")
	assert_false(_guest_rig.pickups.pads[pad].available, "Guest: pad hidden")
	var want: float = Tuning.get_float("driving.hover_height_m")
	assert_true(absf(_h.guest_car_g.global_position.y - want) < 0.35,
		"Guest's own car hovers (%.2f m)" % _h.guest_car_g.global_position.y)
	assert_true(_rig_blend(_h.guest_car_g) > 0.99, "Guest: own car shows rotors")
	assert_false(_host_rig.pickups.pads[pad].available, "Host: pad respawning")
	assert_true(_host_rig.pickups.drone.apply(_h.host_car_h, 0), "Host car becomes a drone")
	await await_physics_frames(60)
	assert_true(_h.host_car_g.hovering, "Guest: remote puppet flagged")
	assert_true(_rig_blend(_h.host_car_g) > 0.99, "Guest: remote puppet shows rotors")
	_host_rig.reset_round()
	await await_physics_frames(60)
	assert_false(_h.guest_car_g.hovering, "Guest own car back to a car")
	assert_false(_h.host_car_g.hovering, "Guest remote car back to a car")
	assert_true(_rig_blend(_h.host_car_g) < 0.01, "rotors folded away")


func _drone_pad_index() -> int:
	for i: int in CombatRig.SANDBOX_PADS.size():
		if str(CombatRig.SANDBOX_PADS[i]["kind"]) == DroneCrate.KIND:
			return i
	return -1


func _rig_blend(car: ChassisPhysics) -> float:
	var rig: DroneRig = car.find_child("DroneRig", true, false) as DroneRig
	return rig.blend if rig != null else -1.0


func _setup() -> void:
	_h = LoopbackHarness.new()
	add_child(_h)
	_h.setup(Vector3(8.0, 1.2, 4.0), 0.0, Vector3(-8.0, 1.2, 4.0), 0.0, 40, 10, 0.05, 29)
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
	for car: ChassisPhysics in [_h.host_car_g, _h.guest_car_g]:
		var rig := DroneRig.new()
		rig.name = "DroneRig"
		car.add_child(rig)
		rig.bind(car, [] as Array[Node3D], null)
