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


## Owner report 2026-12-10: the guide frame stuck out above the roof (car drove through the top
## beam) and the rooftop house had no collider. Frame now ends at roof level; the house is solid.
func test_warsaw_lift_frame_ends_at_roof_and_roof_house_is_solid() -> void:
	var arena: Node3D = (load(ArenaRegistry.scene_path(ArenaRegistry.WARSAW_BEMOWO)) as PackedScene).instantiate() as Node3D
	_world.add_child(arena)
	await await_physics_frames(2)
	var lift: CarLift = arena.find_children("*", "CarLift", true, false)[0] as CarLift
	var roof_y: float = lift.global_position.y + lift.travel_height_m
	var frame_top: float = -INF
	for n: Node in lift.get_node("GuideFrame").get_children():
		if n is MeshInstance3D:
			var mi: MeshInstance3D = n as MeshInstance3D
			frame_top = maxf(frame_top, (mi.global_transform * mi.get_aabb()).end.y)
	assert_true(frame_top <= roof_y + 0.05, "frame top %.2f not above roof %.2f" % [frame_top, roof_y])
	var space: PhysicsDirectSpaceState3D = arena.get_world_3d().direct_space_state
	var house: Dictionary = space.intersect_ray(
			PhysicsRayQueryParameters3D.create(Vector3(6.0, roof_y + 10.0, -68.5), Vector3(6.0, 0.0, -68.5)))
	assert_true(not house.is_empty() and (house["position"] as Vector3).y > roof_y + 2.0,
			"roof house collider tops out above the roof (%s)" % str(house.get("position")))
	var side: Dictionary = space.intersect_ray(
			PhysicsRayQueryParameters3D.create(Vector3(-0.5, roof_y + 1.0, -68.5), Vector3(12.0, roof_y + 1.0, -68.5)))
	assert_true(not side.is_empty() and absf((side["position"] as Vector3).x - 3.0) < 0.1,
			"a car driving east on the roof hits the house's west wall (%s)" % str(side.get("position")))


## T-037: a car rides the real Warsaw lift to the tower roof, drives off north onto the roof and
## stays on it (no frame to pass through, no fall).
func test_warsaw_car_rides_lift_and_drives_onto_roof() -> void:
	tick_budget = 1400
	var arena: Node3D = (load(ArenaRegistry.scene_path(ArenaRegistry.WARSAW_BEMOWO)) as PackedScene).instantiate() as Node3D
	_world.add_child(arena)
	var lift: CarLift = arena.find_children("*", "CarLift", true, false)[0] as CarLift
	var roof_y: float = lift.global_position.y + lift.travel_height_m
	var car: ChassisPhysics = VehicleRegistry.instantiate(VehicleRegistry.BRUISER, 0)
	car.position = lift.global_position + Vector3(0.0, 1.2, 1.0)
	_world.add_child(car)
	var frames_to_top: int = ceili((lift.dwell_bottom_s + lift.travel_s + 0.4) * 60.0)
	for _i: int in frames_to_top:
		ChassisFixture.drive(car, 0.0, 0.0)
		await await_physics_frames(1)
	assert_true(car.global_position.y > roof_y - 0.5, "car at the roof on the lift (y=%.2f, roof %.2f)"
			% [car.global_position.y, roof_y])
	var forward: Vector3 = -car.global_transform.basis.z
	var z0: float = car.global_position.z
	for _i: int in 90:
		ChassisFixture.drive(car, 0.6, 0.0)
		await await_physics_frames(1)
	for _i: int in 30:
		ChassisFixture.drive(car, -1.0, 0.0)
		await await_physics_frames(1)
	var moved: float = (car.global_position.z - z0) * signf(forward.z)
	print("[T-037] lift->roof: moved %.1f m, y %.2f (roof %.2f), z %.1f" % [moved, car.global_position.y, roof_y, car.global_position.z])
	assert_true(car.global_position.z < -64.0, "car drove off the lift onto the roof (z=%.1f)" % car.global_position.z)
	assert_true(absf(car.global_position.y - roof_y) < 1.5, "car stays on the roof (y=%.2f)" % car.global_position.y)
