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


## Guide frame ends at roof level and a car rides `car_lift.tscn` to a roof and drives off onto it.
func test_lift_frame_ends_at_roof_and_car_drives_onto_roof() -> void:
	tick_budget = 1400
	var lift: CarLift = (load(LIFT) as PackedScene).instantiate() as CarLift
	lift.dwell_bottom_s = 0.5
	lift.travel_s = 6.5
	lift.dwell_top_s = 3.5
	_world.add_child(lift)
	var roof_y: float = lift.travel_height_m
	var roof_body := StaticBody3D.new()
	roof_body.collision_layer = 1
	roof_body.position = Vector3(0.0, roof_y * 0.5, -14.4)
	var roof_col := CollisionShape3D.new()
	var roof_box := BoxShape3D.new()
	roof_box.size = Vector3(20.0, roof_y, 22.0)
	roof_col.shape = roof_box
	roof_body.add_child(roof_col)
	_world.add_child(roof_body)
	await await_physics_frames(2)
	var frame_top: float = -INF
	for n: Node in lift.get_node("GuideFrame").get_children():
		if n is MeshInstance3D:
			var mi: MeshInstance3D = n as MeshInstance3D
			frame_top = maxf(frame_top, (mi.global_transform * mi.get_aabb()).end.y)
	assert_true(frame_top <= roof_y + 0.05, "frame top %.2f not above roof %.2f" % [frame_top, roof_y])
	var car: ChassisPhysics = VehicleRegistry.instantiate(VehicleRegistry.BRUISER, 0)
	car.position = Vector3(0.0, 1.2, 1.0)
	_world.add_child(car)
	for _i: int in ceili((lift.dwell_bottom_s + lift.travel_s + 0.3) * 60.0):
		ChassisFixture.drive(car, 0.0, 0.0)
		await await_physics_frames(1)
	assert_true(car.global_position.y > roof_y - 0.5, "car at roof on lift (y=%.2f)" % car.global_position.y)
	for _i: int in 90:
		ChassisFixture.drive(car, 0.6, 0.0)
		await await_physics_frames(1)
	assert_true(car.global_position.z < -4.0, "car drove off lift onto roof (z=%.1f)" % car.global_position.z)
	assert_true(absf(car.global_position.y - roof_y) < 1.5, "car stays on roof (y=%.2f)" % car.global_position.y)
