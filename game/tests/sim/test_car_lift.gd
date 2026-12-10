## Car lift (Warsaw Bemowo tower elevator): verifies a car parked on `car_lift.tscn` rides
## smoothly up to `travel_height_m` and back down without falling through.
extends TestCase

const LIFT: String = "res://arenas/prefabs/car_lift.tscn"

var _world: Node3D = null


func before_each() -> void:
	tick_budget = 2000
	_world = Node3D.new()
	add_child(_world)
	ChassisFixture.build_ground(_world)


func after_each() -> void:
	_world.queue_free()
	await await_process_frames(1)


func test_car_rides_lift_to_roof_and_back() -> void:
	var lift: CarLift = (load(LIFT) as PackedScene).instantiate() as CarLift
	lift.dwell_bottom_s = 0.5
	lift.travel_s = 2.0
	lift.dwell_top_s = 0.5
	lift.travel_height_m = 16.0
	_world.add_child(lift)
	var car: ChassisPhysics = VehicleRegistry.instantiate(VehicleRegistry.BRUISER, 0)
	car.position = Vector3(0.0, 1.0, 0.0)
	_world.add_child(car)
	await await_physics_frames(20)
	var y_start: float = car.global_position.y
	assert_true(y_start < 2.0, "car settled on bottom deck (y=%.2f)" % y_start)
	# Advance to top dwell (0.5 + 2.0 + 0.1 = 2.6 s -> ~156 frames total, ~136 more)
	for _i: int in 140:
		ChassisFixture.drive(car, 0.0, 0.0)
		await await_physics_frames(1)
	var y_top: float = car.global_position.y
	assert_true(lift.current_height_m() > 15.5, "lift reached roof (%.2f)" % lift.current_height_m())
	assert_true(y_top > 15.5, "car rode lift to roof (y=%.2f)" % y_top)
	# Advance back to bottom dwell (~2.5 s -> 150 frames)
	for _i: int in 160:
		ChassisFixture.drive(car, 0.0, 0.0)
		await await_physics_frames(1)
	assert_true(lift.current_height_m() < 0.5, "lift returned to bottom (%.2f)" % lift.current_height_m())
	assert_true(car.global_position.y < 2.5 and car.global_position.y > 0.0,
			"car returned safely to street level (y=%.2f)" % car.global_position.y)
