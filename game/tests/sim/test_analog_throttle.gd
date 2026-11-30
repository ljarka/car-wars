## Analog throttle lever (specs/game-design.md §2.2): half lever settles near half the top speed,
## full lever near the top speed, a full-down lever brakes first and then reverses toward
## `reverse_speed`, centre brakes and holds. World built in code (ChassisFixture).
extends TestCase

var _world: Node3D


func before_each() -> void:
	tick_budget = 1500
	_world = Node3D.new()
	add_child(_world)
	ChassisFixture.build_ground(_world, 600.0)


func after_each() -> void:
	_world.queue_free()


func _settle(car: ChassisPhysics, throttle: float, ticks: int) -> float:
	ChassisFixture.drive(car, throttle)
	await await_physics_frames(ticks)
	return car.forward_speed()


func test_lever_sets_target_speed_brakes_then_reverses() -> void:
	var car: ChassisPhysics = ChassisFixture.spawn_car(_world, Vector3(0.0, 1.2, 250.0))
	await _settle(car, 0.0, 30)
	var top: float = Tuning.get_float("vehicles.prototype.max_speed")
	var half: float = await _settle(car, 0.5, 300)
	print("lever 0.5 -> %.2f m/s (top %.1f)" % [half, top])
	assert_near(half, top * 0.5, top * 0.08, "half lever ~ half top speed")
	var full: float = await _settle(car, 1.0, 300)
	print("lever 1.0 -> %.2f m/s" % full)
	assert_true(full > top * 0.85, "full lever ~ top speed")
	ChassisFixture.drive(car, -1.0)
	var min_speed: float = INF
	var braking_ticks: int = 0
	for tick: int in 480:
		await await_physics_frames(1)
		min_speed = minf(min_speed, car.forward_speed())
		if car.forward_speed() > Tuning.get_float("driving.brake_to_reverse_speed_mps"):
			braking_ticks += 1
	var rev: float = Tuning.get_float("vehicles.prototype.reverse_speed")
	print("lever -1.0: braking %d ticks, reverse %.2f m/s (cap %.1f)" % [braking_ticks, min_speed, rev])
	assert_true(braking_ticks > 10, "brakes first")
	assert_true(min_speed < -rev * 0.8 and min_speed > -rev * 1.1, "then reverses toward reverse_speed")
	var held: float = await _settle(car, 0.0, 240)
	assert_near(held, 0.0, 0.3, "centre brakes and holds")
