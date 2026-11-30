## Shallow water (ADR 0017, specs/game-design.md §7.1): a `water_pool.tscn` slows a car crossing
## it (drag + lower top speed), the car recovers once out, and the zone tracks who is inside.
## World built in code (ChassisFixture). Prints measurements.
extends TestCase

const POOL: String = "res://arenas/prefabs/water_pool.tscn"

var _world: Node3D


func before_each() -> void:
	tick_budget = 1500
	_world = Node3D.new()
	add_child(_world)
	ChassisFixture.build_ground(_world, 400.0)


func after_each() -> void:
	_world.queue_free()


func _pool_at(pos: Vector3) -> WaterZone:
	var pool: WaterZone = (load(POOL) as PackedScene).instantiate() as WaterZone
	pool.position = pos
	_world.add_child(pool)
	return pool


func test_crossing_water_slows_and_recovers() -> void:
	var pool: WaterZone = _pool_at(Vector3(0.0, 0.0, -100.0))
	var car: ChassisPhysics = ChassisFixture.spawn_car(_world, Vector3(0.0, 1.2, 150.0))
	ChassisFixture.drive(car, 0)
	await await_physics_frames(30)
	ChassisFixture.drive(car, 1)
	var entry_speed: float = -1.0
	var min_wet: float = 1e9
	var wet_ticks: int = 0
	var max_inside: int = 0
	var exit_tick: int = -1
	var recovered_tick: int = -1
	var top: float = Tuning.get_float("vehicles.prototype.max_speed")
	for tick: int in 1100:
		await await_physics_frames(1)
		max_inside = maxi(max_inside, pool.cars_inside())
		if car.in_water():
			if entry_speed < 0.0:
				entry_speed = car.forward_speed()
			min_wet = minf(min_wet, car.forward_speed())
			wet_ticks += 1
		elif entry_speed >= 0.0 and exit_tick < 0:
			exit_tick = tick
		elif exit_tick >= 0 and recovered_tick < 0 and car.forward_speed() > top * 0.9:
			recovered_tick = tick
			break
	print("water: entry %.2f m/s -> min %.2f m/s over %d wet ticks, back to 90%% top %.2f s after exit"
		% [entry_speed, min_wet, wet_ticks, (recovered_tick - exit_tick) / 60.0])
	assert_true(entry_speed > top * 0.7, "reached the pool at speed")
	assert_true(min_wet < entry_speed * 0.8, "water slows the car by > 20 %")
	assert_eq(max_inside, 1, "zone tracked the car")
	assert_false(car.in_water(), "dry after leaving")
	assert_eq(pool.cars_inside(), 0, "zone empty after leaving")
	assert_true(recovered_tick > 0 and recovered_tick - exit_tick < 360, "recovers within 6 s")


func test_top_speed_capped_while_wading() -> void:
	_pool_at(Vector3(0.0, 0.0, 0.0))
	var car: ChassisPhysics = ChassisFixture.spawn_car(_world, Vector3(0.0, 1.2, 4.0))
	ChassisFixture.drive(car, 0)
	await await_physics_frames(30)
	assert_true(car.in_water(), "spawned in the pool")
	ChassisFixture.drive(car, 1)
	var best: float = 0.0
	for tick: int in 240:
		await await_physics_frames(1)
		if not car.in_water():
			break
		best = maxf(best, car.forward_speed())
	var cap: float = Tuning.get_float("vehicles.prototype.max_speed") \
		* Tuning.get_float("driving.water_speed_mult")
	print("wading: best %.2f m/s (cap %.2f)" % [best, cap])
	assert_true(best <= cap + 0.5, "never beats the water top speed")
	assert_true(best > 2.0, "still drives in water")
