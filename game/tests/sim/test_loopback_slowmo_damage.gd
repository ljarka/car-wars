## T-012 loopback 2P (ADR 0015 DoD) over `LoopbackHarness` (80 ms RTT, 20 ms jitter, 5 % drop): the
## Host KOs the Guest car; the Guest's `time_scale` follows the snapshot field `time_scale_percent`
## (never the event), returns to `1.0` after the KO Takedown, the Guest presents the replicated
## `slow_mo_trigger`, and its own `DamageVfx` shows the same stages + Total Wreck from snapshot HP.
extends TestCase

var _h: LoopbackHarness = null
var _host_rig: CombatRig = null
var _guest_rig: CombatRig = null


func before_each() -> void:
	tick_budget = 900


func after_each() -> void:
	SlowMoDirector.cancel(&"test")
	SlowMoDirector.bind_authority(Authority)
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


func test_guest_time_scale_follows_snapshot_and_wreck_matches() -> void:
	_setup()
	await await_physics_frames(30)
	var guest_triggers: Array[String] = []
	_h.guest_authority.sim_event.connect(func(kind: StringName, data: Dictionary) -> void:
		if kind == &"slow_mo_trigger":
			guest_triggers.append(str(data["reason"])))
	SlowMoDirector.bind_authority(_h.host_authority)
	var host_hull: DamageHull = _host_rig.hulls[1]
	var guest_dv: DamageVfx = _guest_rig.damage_vfx[1]

	host_hull.apply_damage(roundi(host_hull.max_hp * 0.5), "test")
	var smoking: bool = false
	for _i: int in 40:
		await await_physics_frames(1)
		if guest_dv.stage == DamageVfx.Stage.SMOKING:
			smoking = true
			break
	assert_true(smoking, "Guest shows grey smoke from snapshot HP")
	SlowMoDirector.cancel()  # the 50 % hit was a Heavy Impact; start the KO from a clean state
	await await_physics_frames(10)

	host_hull.apply_damage(9999, "test")
	assert_true(SlowMoDirector.is_takedown_active(), "Host KO Takedown")
	var ko_scale: float = Tuning.get_float("slowmo.ko_scale")
	var followed: bool = false
	var wrecked: bool = false
	for _i: int in 60:
		await await_process_frames(1)
		if absf(_h.guest_session.synced_time_scale - ko_scale) < 0.011:
			followed = true
		if guest_dv.stage == DamageVfx.Stage.WRECKED and guest_dv.wreck.active:
			wrecked = true
		if followed and wrecked:
			break
	assert_true(followed, "Guest time_scale follows the snapshot (%.2f)" % _h.guest_session.synced_time_scale)
	assert_true(wrecked, "Guest Total Wreck from snapshot HP")
	assert_true(guest_dv.wreck.active_debris() >= 4 + Wreck.SCRAP_MIN, "Guest debris simulated locally")
	assert_true(guest_triggers.has("ko"), "Guest got the slow_mo_trigger (presentation)")

	var back: bool = false
	var frames: int = roundi(Tuning.get_int("slowmo.ko_ms") / (1000.0 / 60.0)) + 60
	for _i: int in frames:
		await await_process_frames(1)
		if not SlowMoDirector.is_active() and is_equal_approx(_h.guest_session.synced_time_scale, 1.0):
			back = true
			break
	assert_true(back, "Guest back to 1.0 after the Takedown (%.2f)" % _h.guest_session.synced_time_scale)
	assert_eq(Engine.time_scale, 1.0)

	_host_rig.reset_round()
	var restored: bool = false
	for _i: int in 40:
		await await_physics_frames(1)
		if guest_dv.stage == DamageVfx.Stage.CLEAN and not guest_dv.wreck.active:
			restored = true
			break
	assert_true(restored, "Guest car restored after the round reset")


func _setup() -> void:
	_h = LoopbackHarness.new()
	add_child(_h)
	_h.setup(Vector3(-14.0, 1.0, 0.0), 0.0, Vector3(14.0, 1.0, 0.0), 0.0, 40, 10, 0.05, 77)
	_host_rig = CombatRig.new()
	_h.host_world.add_child(_host_rig)
	_host_rig.setup([_h.host_car_h, _h.guest_car_h],
			[BoostMeter.new(Tuning.config), BoostMeter.new(Tuning.config)], [], 5, _h.host_authority)
	_guest_rig = CombatRig.new()
	_h.guest_world.add_child(_guest_rig)
	_guest_rig.setup([_h.host_car_g, _h.guest_car_g],
			[BoostMeter.new(Tuning.config), BoostMeter.new(Tuning.config)], [], 5, _h.guest_authority)
