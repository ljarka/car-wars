## Loopback 2P train (T-058, ADR 0015 DoD), 80 ms RTT, jitter, 5 % loss: the Guest loads its train
## later than the Host; both run on the shared world clock, so they stay together, also through a
## slow-mo. The Guest's own car on the track is thrown on both peers and loses half its HP once.
extends TestCase

const TRAIN: String = "res://arenas/prefabs/train.tscn"

var _harness: LoopbackHarness = null


func before_each() -> void:
	tick_budget = 4000


func after_each() -> void:
	Engine.time_scale = 1.0
	if _harness != null:
		_harness.teardown()
		_harness.queue_free()
		_harness = null


func test_host_and_guest_agree_on_position_and_damage() -> void:
	_harness = LoopbackHarness.new()
	add_child(_harness)
	_harness.setup(Vector3(-20.0, 1.0, 40.0), 0.0, Vector3(4.0, 1.0, 0.2), 90.0, 40, 10, 0.05, 58)
	var host_hulls: Array[DamageHull] = _hulls(_harness.host_world, _harness.host_car_h, _harness.guest_car_h, _harness.host_authority)
	var host_train: Train = _add_train(_harness.host_world, _harness.host_authority)
	host_train.setup([_harness.host_car_h, _harness.guest_car_h], host_hulls, _harness.host_authority)
	await await_physics_frames(45)
	var guest_hulls: Array[DamageHull] = _hulls(_harness.guest_world, _harness.host_car_g, _harness.guest_car_g, _harness.guest_authority)
	var guest_train: Train = _add_train(_harness.guest_world, _harness.guest_authority)
	guest_train.setup([_harness.host_car_g, _harness.guest_car_g], guest_hulls, _harness.guest_authority)
	await await_physics_frames(30)
	var hits: Array[int] = [0]
	_harness.host_authority.connect("sim_event", func(kind: StringName, data: Dictionary) -> void:
		if kind == &"hit_confirmed" and str(data["source"]) == "train":
			hits[0] += 1)
	var start: float = host_train.schedule.first_warning_s() + Tuning.get_float("train.warning_s")
	var offset: float = start - 0.3 - host_train.clock_s()
	host_train.clock_offset_s = offset
	guest_train.clock_offset_s = offset
	var clock_err: float = 0.0
	var car_err_end: float = 0.0
	for tick: int in 60 * 9:
		# The same slow-mo on both peers (one engine), as after a heavy impact.
		Engine.time_scale = 0.35 if tick > 260 and tick < 300 else 1.0
		_harness.set_guest_input(0.0)
		_harness.set_host_input(0.0)
		await await_physics_frames(1)
		if tick > 30:
			clock_err = maxf(clock_err, absf(host_train.clock_s() - guest_train.clock_s()))
	car_err_end = _harness.guest_error_m()
	var speed: float = host_train.schedule.speed
	print("[T-058] loopback train: max clock gap %.3f s = %.2f m (RTT lead included), car error at rest %.2f m"
			% [clock_err, clock_err * speed, car_err_end])
	assert_true(clock_err < 0.2, "trains together (%.3f s apart)" % clock_err)
	assert_eq(hits[0], 1, "one hit on the Host")
	assert_eq(host_hulls[1].hp, host_hulls[1].max_hp - roundi(host_hulls[1].max_hp * 0.5), "half the HP on the Host")
	assert_eq(guest_hulls[1].hp, host_hulls[1].hp, "the Guest shows the same HP")
	assert_true(absf(_harness.guest_car_h.global_position.z) > 3.0, "thrown clear on the Host")
	assert_true(car_err_end < 0.5, "both peers agree where it landed (%.2f m)" % car_err_end)
	for h: DamageHull in host_hulls + guest_hulls:
		h.teardown()


func _add_train(world: Node3D, auth: Node) -> Train:
	var train: Train = (load(TRAIN) as PackedScene).instantiate() as Train
	train.clock_authority = auth
	world.add_child(train)
	return train


func _hulls(world: Node3D, a: ChassisPhysics, b: ChassisPhysics, auth: Node) -> Array[DamageHull]:
	var out: Array[DamageHull] = []
	for car: ChassisPhysics in [a, b]:
		var hull := DamageHull.new()
		world.add_child(hull)
		hull.setup(car, out.size(), auth)
		out.append(hull)
	return out
