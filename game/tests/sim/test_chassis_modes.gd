## Chassis time-scale safety + control modes (T-004b, ADR 0002 items 3 & 9): equal trajectory in
## simulation time at time_scale 1.0 vs 0.25 (flat + ramp), capture_state -> queue_correction(1.0)
## reproduces a run exactly, PUPPET follows a scripted state, external impulse applies once.
extends TestCase

## Explicit tolerances (ADR 0002): smaller integration steps at 0.25x change the result slightly.
## Flat: measured 0.09 m over 14 m. Ramp + landing (impact is step-sensitive): measured 1.8 % of
## the 111 m path on macOS arm64 and Linux x86_64 -> 3 % of the path.
const FLAT_TOLERANCE_M: float = 0.5
const RAMP_TOLERANCE_FRACTION: float = 0.03

var _world: Node3D


func before_each() -> void:
	tick_budget = 2400
	_world = Node3D.new()
	add_child(_world)
	ChassisFixture.build_ground(_world)


func after_each() -> void:
	Engine.time_scale = 1.0
	_world.queue_free()


## Settles at 1.0x, then drives `sim_seconds` of simulation time at `scale`; returns the state.
func _run(scale: float, sim_seconds: float, with_ramp: bool) -> CarState:
	var world: Node3D = Node3D.new()
	add_child(world)
	ChassisFixture.build_ground(world)
	if with_ramp:
		ChassisFixture.build_ramp(world, Vector3(0, 0, -30), 10.0, 3.0)
	var car: ChassisPhysics = ChassisFixture.spawn_car(world, Vector3(0, 1.2, 0))
	ChassisFixture.drive(car, 0)
	await await_physics_frames(60)
	Engine.time_scale = scale
	ChassisFixture.drive(car, 1, 0.0)
	var start_s: float = car.sim_clock.now_s()
	while car.sim_clock.now_s() - start_s < sim_seconds - 1e-6:
		await get_tree().physics_frame
	Engine.time_scale = 1.0
	var result: CarState = car.capture_state()
	world.queue_free()
	await await_physics_frames(1)
	return result


func test_flat_trajectory_equal_in_sim_time() -> void:
	var normal: CarState = await _run(1.0, 2.0, false)
	var slow: CarState = await _run(0.25, 2.0, false)
	var diff: float = normal.distance_to(slow)
	print("time-scale flat: 1.0x z=%.3f | 0.25x z=%.3f | diff %.3f m (tol %.2f)" % [
		normal.position.z, slow.position.z, diff, FLAT_TOLERANCE_M])
	assert_true(normal.position.z < -10.0, "car moved")
	assert_true(diff < FLAT_TOLERANCE_M, "same place in sim time")
	assert_near(slow.linear_velocity.length(), normal.linear_velocity.length(), 0.5, "same speed")


func test_ramp_trajectory_equal_in_sim_time() -> void:
	var normal: CarState = await _run(1.0, 7.0, true)
	var slow: CarState = await _run(0.25, 7.0, true)
	var diff: float = normal.distance_to(slow)
	var tolerance: float = absf(normal.position.z) * RAMP_TOLERANCE_FRACTION
	print("time-scale ramp: 1.0x %s | 0.25x %s | diff %.3f m (tol %.2f)" % [
		str(normal.position), str(slow.position), diff, tolerance])
	assert_true(normal.position.z < -60.0, "car passed the ramp and landed")
	assert_true(normal.transform().basis.y.y > 0.8 and slow.transform().basis.y.y > 0.8, "both upright")
	assert_true(normal.position.y > 0.6 and slow.position.y > 0.6, "riding on the suspension, not the belly")
	assert_true(diff < tolerance, "same jump in sim time")


## The state written in `_integrate_forces` replaces that tick's integration result, so after the
## correction tick the car IS `saved`, and the replay follows the original run one tick later.
func test_correction_with_blend_one_reproduces_run() -> void:
	var car: ChassisPhysics = ChassisFixture.spawn_car(_world, Vector3(0, 1.2, 0))
	ChassisFixture.drive(car, 0)
	await await_physics_frames(60)
	ChassisFixture.drive(car, 1, 0.3)
	await await_physics_frames(60)
	var saved: CarState = car.capture_state()
	var original: Array[CarState] = []
	for i: int in 45:
		await get_tree().physics_frame
		original.append(car.capture_state())
	car.queue_correction(saved, 1.0)
	await get_tree().physics_frame
	var adopted: CarState = car.capture_state()
	assert_true(adopted.distance_to(saved) < 1e-5, "after the correction tick the car is the target")
	assert_true(adopted.linear_velocity.distance_to(saved.linear_velocity) < 1e-5, "velocity adopted")
	var worst: float = 0.0
	for i: int in 44:
		await get_tree().physics_frame
		worst = maxf(worst, car.capture_state().distance_to(original[i]))
	print("correction replay: max deviation from the original run %.8f m" % worst)
	assert_true(worst < 1e-4, "replay reproduces the original run exactly")


func test_puppet_follows_scripted_state() -> void:
	var car: ChassisPhysics = ChassisFixture.spawn_car(_world, Vector3(0, 1.2, 0))
	await await_physics_frames(5)
	car.control_mode = ChassisPhysics.ControlMode.PUPPET
	var scripted: CarState = CarState.new()
	for i: int in 30:
		scripted.position = Vector3(5.0 + i * 0.5, 3.0, -2.0)
		scripted.rotation = Quaternion(Vector3.UP, deg_to_rad(i * 3.0))
		car.set_puppet_state(scripted)
		await get_tree().physics_frame
		assert_true(car.global_position.distance_to(scripted.position) < 1e-4, "frame %d follows" % i)
	assert_near(car.global_position.y, 3.0, 1e-4, "no gravity in PUPPET")
	assert_true(car.capture_state().position.is_equal_approx(scripted.position), "capture = scripted")
	car.control_mode = ChassisPhysics.ControlMode.AUTHORITATIVE
	await await_physics_frames(30)
	assert_true(car.global_position.y < 3.0, "physics resumes after PUPPET")


func test_external_impulse_applies_once() -> void:
	var car: ChassisPhysics = ChassisFixture.spawn_car(_world, Vector3(0, 60.0, 0))
	await await_physics_frames(2)
	var before: float = car.linear_velocity.x
	car.apply_external_impulse(Vector3(car.mass * 5.0, 0, 0))
	await await_physics_frames(2)
	var after: float = car.linear_velocity.x
	await await_physics_frames(20)
	var later: float = car.linear_velocity.x
	print("impulse: vx %.4f -> %.4f -> %.4f (expected +5.0)" % [before, after, later])
	assert_near(after - before, 5.0, 0.05, "impulse/mass = +5 m/s")
	assert_true(later <= after + 1e-4, "never applied again")
