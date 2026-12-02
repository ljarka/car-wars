## T-013 loopback 2P Compactor (ADR 0015 DoD, networking §3.5) over `LoopbackHarness` (80 ms RTT,
## 20 ms jitter, 5 % drop). Guest as victim: `PUPPET` strictly from snapshot bit 5, attached to the
## shown Crusher's `CompactorBay` (gap < 0.3 m), on the Host's launch 300 ms after the eject and
## re-converged once landed. Guest as
## Crusher: predicts the reduced drive scale from bit 8, renders the victim on its local bay and
## blends without a jump on eject.
extends TestCase

var _h: LoopbackHarness = null
var _host_rig: CombatRig = null
var _guest_rig: CombatRig = null


func before_each() -> void:
	tick_budget = 900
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


func test_guest_as_victim_follows_snapshot_bit_and_reconverges() -> void:
	_setup(["crusher", "prototype"], Vector3(-12.0, 1.4, 0.0), Vector3(-12.0, 1.2, -6.5))
	await await_physics_frames(40)
	var victim: ChassisPhysics = _h.guest_car_g
	_press(_host_rig, 0)
	assert_true(_host_rig.specials[0].is_busy(), "Host grabbed the Guest car")
	assert_eq(victim.control_mode, ChassisPhysics.ControlMode.PREDICTED, "not before the snapshot")
	var attached: bool = false
	var worst_gap: float = 0.0
	var gaps: int = 0
	for _i: int in 140:
		await await_physics_frames(1)
		if victim.control_mode == ChassisPhysics.ControlMode.PUPPET:
			attached = true
			gaps += 1
			if gaps <= _grab_frames():
				continue  # easing onto the bay like the Host's grab tween
			var bay: Vector3 = (_guest_rig.specials[0] as CompactorSpecial).grab.bay_transform().origin
			worst_gap = maxf(worst_gap, victim.global_position.distance_to(bay))
		elif attached:
			break
	assert_true(attached and gaps > 20, "Guest car PUPPET from bit 5 (%d frames)" % gaps)
	assert_true(worst_gap < 0.3, "stays on the shown Crusher's bay (worst %.3f m)" % worst_gap)
	assert_eq(victim.control_mode, ChassisPhysics.ControlMode.PREDICTED, "back to PREDICTED on bit 5 clear")
	await await_physics_frames(18)  # 300 ms: on the Host's trajectory (a predicted car flies ahead)
	var dv: float = victim.linear_velocity.distance_to(_h.guest_car_h.linear_velocity)
	assert_true(dv < 1.0, "Guest follows the Host launch 300 ms after eject (dv %.2f m/s)" % dv)
	await await_physics_frames(150)  # landed and settled
	assert_true(_h.guest_error_m() < 0.3, "re-converged after the throw (%.2f m)" % _h.guest_error_m())


func test_guest_as_crusher_predicts_drive_scale_and_renders_victim() -> void:
	_setup(["prototype", "crusher"], Vector3(12.0, 1.2, -6.5), Vector3(12.0, 1.4, 0.0))
	await await_physics_frames(40)
	_press(_host_rig, 1)  # the Host consumed the Guest's Special press
	assert_true(_host_rig.specials[1].is_busy(), "Host grabbed for the Guest Crusher")
	var shown: ChassisPhysics = _h.host_car_g
	var scaled: bool = false
	var on_bay: bool = false
	var worst_gap: float = 0.0
	var max_step: float = 0.0
	var held: int = 0
	var last: Vector3 = shown.global_position
	for _i: int in 160:
		await await_physics_frames(1)
		if is_equal_approx(_h.guest_car_g.drive_scale, Tuning.get_float("weapons.compactor_drive_scale")):
			scaled = true
		var sp: CompactorSpecial = _guest_rig.specials[1]
		if sp.attached_slot() == 0:
			held += 1
		if held > _grab_frames() and sp.attached_slot() == 0:
			on_bay = true
			worst_gap = maxf(worst_gap, shown.global_position.distance_to(sp.grab.bay_transform().origin))
		max_step = maxf(max_step, shown.global_position.distance_to(last))
		last = shown.global_position
	assert_true(scaled, "Guest predicts compactor_drive_scale from bit 8")
	assert_true(on_bay and worst_gap < 0.3, "victim on the Guest's own bay (worst %.3f m)" % worst_gap)
	assert_near(_h.guest_car_g.drive_scale, 1.0, 1e-4, "full speed after the crush")
	assert_true(max_step < 1.0, "no jump when the victim blends back (max %.2f m/frame)" % max_step)


func _press(rig: CombatRig, slot: int) -> void:
	rig.loadouts[slot].add_charges(1)
	var inp := PlayerInput.new()
	inp.special_counter = 1
	rig.step_slot(slot, inp, PlayerInput.new(), 1.0 / 60.0)


func _setup(ids: Array[String], host_pos: Vector3, guest_pos: Vector3) -> void:
	_h = LoopbackHarness.new()
	_h.vehicle_ids = ids
	add_child(_h)
	_h.setup(host_pos, 0.0, guest_pos, 0.0, 40, 10, 0.05, 23)
	_host_rig = CombatRig.new()
	_h.host_world.add_child(_host_rig)
	_host_rig.setup([_h.host_car_h, _h.guest_car_h],
			[BoostMeter.new(Tuning.config), BoostMeter.new(Tuning.config)], [], 5, _h.host_authority)
	_guest_rig = CombatRig.new()
	_h.guest_world.add_child(_guest_rig)
	_guest_rig.setup([_h.host_car_g, _h.guest_car_g],
			[BoostMeter.new(Tuning.config), BoostMeter.new(Tuning.config)], [], 5, _h.guest_authority)


func _grab_frames() -> int:
	return ceili(Tuning.get_int("weapons.compactor_grab_ms") / (1000.0 / 60.0)) + 1
