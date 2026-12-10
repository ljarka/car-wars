## Conveyor belt (T-035): a held car on `conveyor_belt.tscn` rides along its local -Z at about
## `driving.conveyor_speed_mps`, throttle adds to the belt, driving against it is slow, and a car
## that leaves the belt drives on plain ground again.
extends TestCase

const BELT: String = "res://arenas/prefabs/conveyor_belt.tscn"
## Long enough that the car stays on the belt for the whole run (prefab segments are 20 m).
const SEGMENTS: int = 6
const SEG_LEN: float = 20.0

var _world: Node3D = null


func before_each() -> void:
	tick_budget = 1500
	_world = Node3D.new()
	add_child(_world)
	ChassisFixture.build_ground(_world)


func after_each() -> void:
	_world.queue_free()
	await await_process_frames(1)


## Belt segments along Z from z = +SEG_LEN * SEGMENTS / 2 down to its negative; cars move toward -Z.
func _lay_belt() -> Array[ConveyorBelt]:
	var out: Array[ConveyorBelt] = []
	for i: int in SEGMENTS:
		var belt: ConveyorBelt = (load(BELT) as PackedScene).instantiate() as ConveyorBelt
		belt.position = Vector3(0.0, 0.0, (i - (SEGMENTS - 1) / 2.0) * SEG_LEN)
		_world.add_child(belt)
		out.append(belt)
	return out


func _car(pos: Vector3, yaw_deg: float = 0.0) -> ChassisPhysics:
	var car: ChassisPhysics = VehicleRegistry.instantiate(VehicleRegistry.BRUISER, 0)
	car.position = pos
	car.rotation_degrees.y = yaw_deg
	_world.add_child(car)
	return car


func _speed_after(car: ChassisPhysics, throttle: float, ticks: int) -> float:
	for i: int in ticks:
		ChassisFixture.drive(car, throttle, 0.0)
		await await_physics_frames(1)
	return car.linear_velocity.z


func test_held_car_rides_the_belt() -> void:
	var belts: Array[ConveyorBelt] = _lay_belt()
	var car: ChassisPhysics = _car(Vector3(0.0, 1.2, 40.0), 90.0)   # parked sideways on it
	var z0: float = car.global_position.z
	var vz: float = await _speed_after(car, 0.0, 180)
	var belt_speed: float = Tuning.config.get_float("driving.conveyor_speed_mps")
	var inside: int = 0
	for belt: ConveyorBelt in belts:
		inside += belt.cars_inside()
	assert_eq(inside, 1, "still on the belt")
	assert_true(-vz > belt_speed * 0.85, "carried at ~belt speed (%.2f of %.2f m/s)" % [-vz, belt_speed])
	assert_true(z0 - car.global_position.z > belt_speed * 1.5, "moved %.1f m" % (z0 - car.global_position.z))


func test_throttle_adds_to_the_belt_and_against_it_is_slow() -> void:
	_lay_belt()
	var plain: ChassisPhysics = _car(Vector3(30.0, 1.2, 50.0))      # beside the belt, facing -Z
	var with_belt: ChassisPhysics = _car(Vector3(0.0, 1.2, 50.0))   # on it, facing -Z
	var against: ChassisPhysics = _car(Vector3(0.0, 1.2, -50.0), 180.0)   # on it, facing +Z
	await await_physics_frames(10)
	var belt_speed: float = Tuning.config.get_float("driving.conveyor_speed_mps")
	for i: int in 150:
		for car: ChassisPhysics in [plain, with_belt, against]:
			ChassisFixture.drive(car, 0.6, 0.0)
		await await_physics_frames(1)
	var v_plain: float = -plain.linear_velocity.z
	var v_with: float = -with_belt.linear_velocity.z
	var v_against: float = against.linear_velocity.z
	print("[T-035] belt: plain %.2f, with belt %.2f, against %.2f m/s (belt %.2f)"
			% [v_plain, v_with, v_against, belt_speed])
	assert_true(v_with > v_plain + belt_speed * 0.7, "with the belt is faster")
	assert_true(v_against < v_plain - belt_speed * 0.7, "against the belt is slower")


func test_car_off_the_belt_has_still_ground() -> void:
	_lay_belt()
	var car: ChassisPhysics = _car(Vector3(12.0, 1.2, 0.0))
	await await_physics_frames(60)
	assert_eq(car.ground_velocity(), Vector3.ZERO, "no belt under it")
	assert_true(car.linear_velocity.length() < 0.5, "a held car stays put off the belt")
