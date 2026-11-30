## Drive-through barn (ADR 0017): a car driving straight through `barn.tscn` (door to door)
## keeps its speed and line; a car hitting the side wall is stopped.
extends TestCase

const BARN: String = "res://arenas/prefabs/barn.tscn"

var _world: Node3D


func before_each() -> void:
	tick_budget = 900
	_world = Node3D.new()
	add_child(_world)
	ChassisFixture.build_ground(_world, 400.0)
	var barn: Node3D = (load(BARN) as PackedScene).instantiate() as Node3D
	_world.add_child(barn)


func after_each() -> void:
	_world.queue_free()


func test_drive_through_doors() -> void:
	var car: ChassisPhysics = ChassisFixture.spawn_car(_world, Vector3(0.0, 1.2, 60.0))
	ChassisFixture.drive(car, 0)
	await await_physics_frames(30)
	ChassisFixture.drive(car, 1)
	var min_speed_inside: float = 1e9
	for tick: int in 480:
		await await_physics_frames(1)
		if absf(car.global_position.z) < 7.0:
			min_speed_inside = minf(min_speed_inside, car.forward_speed())
		if car.global_position.z < -20.0:
			break
	print("barn: through at min %.2f m/s, exit x=%.2f z=%.2f" % [min_speed_inside,
		car.global_position.x, car.global_position.z])
	assert_true(car.global_position.z < -20.0, "came out of the far door")
	assert_true(absf(car.global_position.x) < 0.5, "kept its line (no wall contact)")
	assert_true(min_speed_inside > 20.0, "no slowdown inside")


func test_side_wall_blocks() -> void:
	var car: ChassisPhysics = ChassisFixture.spawn_car(_world, Vector3(25.0, 1.2, 0.0), 90.0)
	ChassisFixture.drive(car, 0)
	await await_physics_frames(30)
	ChassisFixture.drive(car, 1)
	await await_physics_frames(240)
	print("barn wall: car stopped at x=%.2f" % car.global_position.x)
	assert_true(car.global_position.x > 5.0 and car.global_position.x < 9.0,
		"drove into the side wall and was stopped outside it")
