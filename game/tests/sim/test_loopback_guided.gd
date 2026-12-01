## T-011 loopback 2P guided ordnance (ADR 0015 DoD) over `LoopbackHarness` (80 ms RTT, 20 ms
## jitter, 5 % drop). Host fires at the Guest car; asserts on the Guest's real nodes: the Sky
## Mortar warning ring sits on `target_pos`, shell nodes follow the Host's shell at the playhead,
## the blast is presented no earlier than the shell arrives on the playhead, and a Homing Missile
## knockback on the Guest car re-converges within 300 ms (chassis impulse -> `EXTERNAL_IMPULSE`).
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


func test_guest_ring_shell_follow_and_blast_on_playhead() -> void:
	_setup(Vector3(-14.0, 1.0, 0.0), 0.0, Vector3(14.0, 1.0, 0.0), 0.0, 41)
	await await_physics_frames(30)
	var fired: Array[Dictionary] = []
	_h.host_authority.sim_event.connect(func(kind: StringName, data: Dictionary) -> void:
		if kind == &"weapon_fired":
			fired.append(data))
	var blast_tick: Array[int] = []
	_h.host_authority.envelope_emitted.connect(func(env: Dictionary) -> void:
		if str(env["kind"]) == "projectile_exploded":
			blast_tick.append(int(env["sim_tick"])))
	var presented_at: Array[float] = []
	_guest_rig.fx.explosion_presented.connect(func(_id: int, _t: int, _p: Vector3) -> void:
		presented_at.append(_h.guest_session.interpolator.playout_tick()))
	var host_track: Dictionary = {}  # host sim_tick -> shell position

	_fire(WeaponRegistry.SKY_MORTAR)
	assert_eq(fired.size(), 1, "Host fired the Sky Mortar")
	var pid: int = int(fired[0]["proj_id"])
	var land: Vector3 = fired[0]["target_pos"] as Vector3
	var ring_ok: bool = false
	var follow_checks: int = 0
	var worst_m: float = 0.0
	for _i: int in 200:
		await await_physics_frames(1)
		for e: Dictionary in _host_rig.pool.active_entries():
			if int(e["id"]) == pid:
				host_track[_h.host_session.sim_tick] = e["position"]
		var ring: MortarWarningRing = _guest_rig.fx.ring_node(pid)
		if ring != null and ring.global_position.distance_to(land) < 0.1:
			ring_ok = true
		var node: Node3D = _guest_rig.view.visual_node(pid)
		var head: int = floori(_h.guest_session.interpolator.playout_tick())
		if node != null and host_track.has(head) and host_track.has(head + 1):
			var frac: float = _h.guest_session.interpolator.playout_tick() - float(head)
			var want: Vector3 = (host_track[head] as Vector3).lerp(host_track[head + 1] as Vector3, frac)
			worst_m = maxf(worst_m, node.global_position.distance_to(want))
			follow_checks += 1
		if not presented_at.is_empty():
			break
	assert_true(ring_ok, "Guest warning ring on target_pos")
	assert_true(follow_checks > 20, "Guest shell node tracked (%d checks)" % follow_checks)
	assert_true(worst_m < 1.5, "Guest shell follows the Host's at the playhead (worst %.2f m)" % worst_m)
	assert_eq(blast_tick.size(), 1, "Host detonated once")
	assert_eq(presented_at.size(), 1, "Guest presented the blast once")
	if blast_tick.size() == 1 and presented_at.size() == 1:
		assert_true(presented_at[0] >= float(blast_tick[0]) - 1e-3,
				"blast at playhead %.1f >= Host impact tick %d" % [presented_at[0], blast_tick[0]])
	assert_true(_guest_rig.view.visual_node(pid) == null, "shell node gone with the blast")


func test_homing_knockback_on_guest_converges_within_300ms() -> void:
	_setup(Vector3(-16.0, 1.0, 0.0), -90.0, Vector3(4.0, 1.0, 0.0), 0.0, 43)
	await await_physics_frames(60)
	var hp0: int = _host_rig.hulls[1].hp
	_fire(WeaponRegistry.HOMING_MISSILE)
	assert_true(_host_rig.pool.is_locked_on(1), "Host missile locked on the Guest car")
	var hit_frame: int = -1
	for frame: int in 90:
		await await_physics_frames(1)
		if _host_rig.hulls[1].hp < hp0:
			hit_frame = frame
			break
	assert_true(hit_frame >= 0, "missile hit the Guest car")
	await await_physics_frames(18)  # 300 ms
	var err: float = _h.guest_error_m()
	assert_true(err < 0.5, "Guest car re-converged < 0.5 m within 300 ms (got %.3f)" % err)
	assert_true(_h.guest_session.prediction.authority_follows
			+ _h.guest_session.prediction.hard_snaps > 0, "EXTERNAL_IMPULSE -> authority-follow")
	assert_eq(_guest_rig.hulls[1].hp, _host_rig.hulls[1].hp, "Guest HP matches Host")


func _setup(host_pos: Vector3, host_yaw: float, guest_pos: Vector3, guest_yaw: float,
		seed_value: int) -> void:
	_h = LoopbackHarness.new()
	add_child(_h)
	_h.setup(host_pos, host_yaw, guest_pos, guest_yaw, 40, 10, 0.05, seed_value)
	_host_rig = CombatRig.new()
	_h.host_world.add_child(_host_rig)
	_host_rig.setup([_h.host_car_h, _h.guest_car_h],
			[BoostMeter.new(Tuning.config), BoostMeter.new(Tuning.config)], [], 5, _h.host_authority)
	_guest_rig = CombatRig.new()
	_h.guest_world.add_child(_guest_rig)
	_guest_rig.setup([_h.host_car_g, _h.guest_car_g],
			[BoostMeter.new(Tuning.config), BoostMeter.new(Tuning.config)], [], 5, _h.guest_authority)


func _fire(weapon_id: int) -> void:
	_host_rig.loadouts[0].equip_standard(weapon_id)
	var inp := PlayerInput.new()
	inp.fire_held = true
	_host_rig.step_slot(0, inp, null, 1.0 / 60.0)
