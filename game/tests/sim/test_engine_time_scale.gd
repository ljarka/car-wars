## Engine spike (ADR 0002 item 3, T-001): under `--fixed-fps 60` with `Engine.time_scale = 0.25`
## the engine still runs one physics tick per frame and every tick's `delta` / `state.step` is
## `0.25 / 60`; a falling body covers the same distance in *simulation* time at 1.0 and 0.25
## (within 1%). If this fails, update ADR 0002 before T-004b.
extends TestCase

const SLOW: float = 0.25
const SIM_SECONDS: float = 2.0


## Records every physics step from inside the solver callback, so position, velocity and
## simulation time are all sampled at the same point of the tick.
class StepProbe:
	extends RigidBody3D
	var steps: PackedFloat64Array = PackedFloat64Array()
	var heights: PackedFloat64Array = PackedFloat64Array()
	var speeds: PackedFloat64Array = PackedFloat64Array()

	func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
		steps.append(state.step)
		heights.append(state.transform.origin.y)
		speeds.append(absf(state.linear_velocity.y))

	func clear() -> void:
		steps.clear()
		heights.clear()
		speeds.clear()

	func sim_time() -> float:
		var total: float = 0.0
		for s: float in steps:
			total += s
		return total


class TickCounter:
	extends Node
	var deltas: PackedFloat64Array = PackedFloat64Array()

	func _physics_process(delta: float) -> void:
		deltas.append(delta)


func before_each() -> void:
	tick_budget = 1200


func test_slow_mo_keeps_tick_count_and_scales_step() -> void:
	var probe: StepProbe = _make_body(StepProbe.new()) as StepProbe
	probe.gravity_scale = 0.0
	var counter: TickCounter = TickCounter.new()
	add_child(counter)
	await await_physics_frames(2)
	Engine.time_scale = SLOW
	await await_process_frames(2)
	probe.clear()
	counter.deltas.clear()
	await await_process_frames(60)
	Engine.time_scale = 1.0
	var expected: float = SLOW / 60.0
	assert_eq(counter.deltas.size(), 60, "physics ticks in 60 frames")
	assert_eq(probe.steps.size(), 60, "_integrate_forces calls in 60 frames")
	for d: float in counter.deltas:
		assert_near(d, expected, 1e-9, "_physics_process delta")
	for s: float in probe.steps:
		assert_near(s, expected, 1e-6, "state.step")
	print("time_scale spike: ticks=%d step=%.9f expected=%.9f" % [
		probe.steps.size(), probe.steps[0] if probe.steps.size() > 0 else -1.0, expected])
	probe.queue_free()
	counter.queue_free()


func test_fall_distance_equal_in_sim_time() -> void:
	var normal: Vector2 = await _drop(1.0)
	var slow: Vector2 = await _drop(SLOW)
	print("fall over %.1f s sim: 1.0x d=%.5f v=%.5f | %.2fx d=%.5f v=%.5f" % [
		SIM_SECONDS, normal.x, normal.y, SLOW, slow.x, slow.y])
	assert_true(normal.x > 1.0, "body must fall")
	assert_near(slow.x, normal.x, absf(normal.x) * 0.01, "distance within 1%")
	assert_near(slow.y, normal.y, absf(normal.y) * 0.01, "speed within 1%")


## Returns (fallen distance minus v0·T, speed gained) over SIM_SECONDS of simulation time at
## `scale`, sampled inside `_integrate_forces`. Subtracting v0·T removes the fall during the
## alignment frames, so both runs measure 0.5·g·T² from the same start.
func _drop(scale: float) -> Vector2:
	var probe: StepProbe = _make_body(StepProbe.new()) as StepProbe
	Engine.time_scale = scale
	await await_process_frames(2)
	probe.clear()
	while probe.steps.size() < 2 or probe.sim_time() - probe.steps[0] < SIM_SECONDS - 1e-6:
		await get_tree().physics_frame
	Engine.time_scale = 1.0
	var last: int = probe.steps.size() - 1
	var elapsed: float = probe.sim_time() - probe.steps[0]
	var fallen: float = probe.heights[0] - probe.heights[last] - probe.speeds[0] * elapsed
	var result: Vector2 = Vector2(fallen, probe.speeds[last] - probe.speeds[0])
	probe.queue_free()
	return result


func _make_body(body: RigidBody3D) -> RigidBody3D:
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	body.add_child(shape)
	body.can_sleep = false
	body.custom_integrator = false
	body.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	body.linear_damp = 0.0
	body.position = Vector3(0.0, 1000.0, 0.0)
	add_child(body)
	return body
