## Visual front-wheel steering of `veh:prototype`: steer right turns the front wheels right
## (their forward axis points to the car's +X), the back wheels stay straight, and a PUPPET car
## turning right shows right-turned wheels from its placed transforms alone.
extends TestCase

const CAR_SCENE: String = "res://vehicles/prototype/prototype_car.tscn"
const SPAWN: Vector3 = Vector3(0.0, 1.2, 0.0)
const PUPPET_SPEED_MPS: float = 10.0
const PUPPET_YAW_RATE: float = 1.2

var _world: Node3D


func before_each() -> void:
	tick_budget = 600
	_world = Node3D.new()
	add_child(_world)
	ChassisFixture.build_ground(_world)


func after_each() -> void:
	_world.queue_free()
	await await_process_frames(1)


func _spawn() -> ChassisPhysics:
	var car: ChassisPhysics = (load(CAR_SCENE) as PackedScene).instantiate() as ChassisPhysics
	car.position = SPAWN
	_world.add_child(car)
	return car


## Sine of the wheel's steer angle in the car's frame (+ = right). The axle points along ±X; a
## right turn rotates it clockwise seen from above: +X goes toward +Z and -X toward -Z.
func _wheel_yaw_right(car: ChassisPhysics, wheel_name: String) -> float:
	var wheel: Node3D = car.find_child(wheel_name, true, false) as Node3D
	var axle: Vector3 = (car.global_transform.basis.inverse() * wheel.global_transform.basis.x).normalized()
	return signf(axle.x) * axle.z


func test_front_wheels_follow_steer_input() -> void:
	var car: ChassisPhysics = _spawn()
	await await_physics_frames(30)
	ChassisFixture.drive(car, 0, 1.0)
	await await_process_frames(60)
	var front: float = _wheel_yaw_right(car, "wheel-front-left")
	var back: float = _wheel_yaw_right(car, "wheel-back-left")
	var max_sin: float = sin(deg_to_rad(Tuning.get_float("vfx.wheel_steer_max_deg")))
	print("steer right: front %.3f back %.3f (max %.3f)" % [front, back, max_sin])
	assert_near(front, max_sin, 0.05, "front wheel turned right to the max angle")
	assert_near(back, 0.0, 0.01, "back wheel stays straight")
	ChassisFixture.drive(car, 0, -1.0)
	await await_process_frames(60)
	assert_near(_wheel_yaw_right(car, "wheel-front-right"), -max_sin, 0.05, "front wheel turned left")


func test_puppet_turning_right_shows_right_steer() -> void:
	var car: ChassisPhysics = _spawn()
	car.control_mode = ChassisPhysics.ControlMode.PUPPET
	var xf: Transform3D = Transform3D(Basis.IDENTITY, SPAWN)
	for i: int in 60:
		var dt: float = 1.0 / 60.0
		xf.basis = xf.basis.rotated(Vector3.UP, -PUPPET_YAW_RATE * dt)
		xf.origin += -xf.basis.z * PUPPET_SPEED_MPS * dt
		car.global_transform = xf
		await await_process_frames(1)
	var front: float = _wheel_yaw_right(car, "wheel-front-left")
	print("puppet right turn: front %.3f" % front)
	assert_true(front > 0.1, "remote car turning right shows right-turned front wheels")


func test_reverse_lights_turn_on_only_while_reversing() -> void:
	var car: ChassisPhysics = _spawn()
	var visual: Node = car.get_node("Visual")
	await await_physics_frames(30)
	assert_false(visual.get("reversing") as bool, "reverse lights off at rest")
	assert_false(visual.get("braking") as bool, "brake lights off at rest")
	ChassisFixture.drive(car, -1.0, 0.0)
	await await_physics_frames(45)
	assert_true(visual.get("reversing") as bool, "reverse lights on while reversing")
	assert_false(visual.get("braking") as bool, "brake lights stay off while reversing")
	ChassisFixture.drive(car, 1.0, 0.0)
	await await_physics_frames(60)
	assert_false(visual.get("reversing") as bool, "reverse lights off when driving forward")
