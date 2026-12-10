## Warsaw Bemowo car park doors (T-033): `GarageDoor` rolls up while a car is within
## `weapons.garage_door_range_m`, rolls down after it leaves, and a shut door blocks a car
## (`range_override_m`, so the test never touches the saved tuning).
extends TestCase

const DOOR: String = "res://arenas/prefabs/garage_door.tscn"

var _world: Node3D = null


func before_each() -> void:
	tick_budget = 2000
	_world = Node3D.new()
	add_child(_world)
	ChassisFixture.build_ground(_world)


func after_each() -> void:
	_world.queue_free()
	await await_process_frames(1)


func _door(pos: Vector3, yaw_deg: float) -> GarageDoor:
	var door: GarageDoor = (load(DOOR) as PackedScene).instantiate() as GarageDoor
	door.position = pos
	door.rotation_degrees.y = yaw_deg
	_world.add_child(door)
	return door


func _car(pos: Vector3) -> ChassisPhysics:
	var car: ChassisPhysics = VehicleRegistry.instantiate(VehicleRegistry.BRUISER, 0)
	car.position = pos
	_world.add_child(car)
	return car


func test_door_rolls_up_for_a_near_car_and_down_after() -> void:
	var door: GarageDoor = _door(Vector3.ZERO, 0.0)
	var car: ChassisPhysics = _car(Vector3(8.0, 1.2, 0.0))
	await await_physics_frames(90)
	assert_true(door.openness > 0.95, "open for the near car (%.2f)" % door.openness)
	var shape: CollisionShape3D = door.get_node("Shape") as CollisionShape3D
	assert_true(shape.disabled, "rolled-up shutter no longer blocks")
	car.global_position = Vector3(60.0, 1.2, 0.0)
	await await_physics_frames(120)
	assert_true(door.openness < 0.05, "shut after the car left (%.2f)" % door.openness)
	assert_false(shape.disabled, "shut shutter blocks again")


func test_shut_door_blocks_a_car() -> void:
	var door: GarageDoor = _door(Vector3.ZERO, 90.0)               # shutter across the X axis
	door.range_override_m = 0.5                                    # never opens in time
	var car: ChassisPhysics = _car(Vector3(0.0, 1.2, 14.0))        # facing -Z, toward the door
	await await_physics_frames(20)
	for i: int in 180:
		ChassisFixture.drive(car, 0.6, 0.0)
		await await_physics_frames(1)
	assert_true(car.global_position.z > 0.5, "stopped at the shut door (z %.2f)" % car.global_position.z)
