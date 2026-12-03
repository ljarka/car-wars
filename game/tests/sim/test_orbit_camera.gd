## Look-around camera: while the target is (nearly) stopped, `orbit(relative)` swings the camera
## around it; once it moves again the orbit eases back behind the car. The controller wires a
## camera-side drag to this rig (tap still fires); this file covers the rig itself.
extends TestCase

const SPAWN: Vector3 = Vector3(0.0, 1.2, 0.0)
const MOVE_MPS: float = 10.0

var _world: Node3D
var _car: ChassisPhysics
var _camera: ChaseCamera


func before_each() -> void:
	tick_budget = 600
	_world = Node3D.new()
	add_child(_world)
	ChassisFixture.build_ground(_world)
	_car = ChassisFixture.spawn_car(_world, SPAWN)
	_camera = ChaseCamera.new()
	_camera.target = _car
	_world.add_child(_camera)
	await await_physics_frames(30)


func after_each() -> void:
	_world.queue_free()
	await await_process_frames(1)


func test_orbit_while_stopped_swings_the_camera() -> void:
	assert_true(_camera.can_orbit(), "stopped car allows the orbit")
	var pos_before: Vector3 = _camera.global_position
	_camera.orbit(Vector2(300.0, 0.0))
	assert_true(absf(_camera.orbit_yaw_deg) > 1.0, "drag swings the orbit yaw")
	await await_process_frames(2)
	assert_true(_camera.global_position.distance_to(pos_before) > 0.05,
			"camera swung around the car")


func test_orbit_ignored_while_moving() -> void:
	_car.linear_velocity = Vector3(0.0, 0.0, -MOVE_MPS)
	assert_false(_camera.can_orbit(), "moving car disallows the orbit")
	_camera.orbit(Vector2(300.0, 0.0))
	assert_eq(_camera.orbit_yaw_deg, 0.0, "moving car ignores the drag")
	assert_eq(_camera.orbit_pitch_deg, 0.0, "moving car ignores the drag")


func test_orbit_eases_back_once_moving() -> void:
	_camera.orbit(Vector2(300.0, 0.0))
	var yaw0: float = _camera.orbit_yaw_deg
	assert_true(absf(yaw0) > 1.0, "orbit applied while stopped")
	ChassisFixture.drive(_car, 1.0)
	await await_process_frames(60)
	print("orbit eased: %.1f -> %.1f deg" % [yaw0, _camera.orbit_yaw_deg])
	assert_true(absf(_camera.orbit_yaw_deg) < absf(yaw0) * 0.5,
			"orbit eases back once the car moves")


func test_snap_zeroes_orbit() -> void:
	_camera.orbit(Vector2(300.0, 50.0))
	assert_true(absf(_camera.orbit_yaw_deg) > 1.0 or absf(_camera.orbit_pitch_deg) > 1.0,
			"orbit applied while stopped")
	_camera.snap()
	assert_eq(_camera.orbit_yaw_deg, 0.0, "snap zeroes the yaw")
	assert_eq(_camera.orbit_pitch_deg, 0.0, "snap zeroes the pitch")


func test_wall_behind_car_lifts_camera_above_roof() -> void:
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20.0, 8.0, 1.0)
	shape.shape = box
	wall.add_child(shape)
	wall.position = Vector3(0.0, 4.0, 1.6)
	add_child(wall)
	await await_physics_frames(2)
	_camera.snap()
	await await_process_frames(2)
	assert_true(_camera.global_position.y > _car.global_position.y + 1.8,
			"wall right behind the car lifts the camera above the roof instead of clipping inside")
	wall.queue_free()
