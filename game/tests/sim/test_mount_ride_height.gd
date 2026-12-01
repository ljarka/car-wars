## Weapon mount markers follow the car model when suspension tuning changes the ride height
## (phone bug 2026-12-02: a raised suspension left every weapon pod floating above the car), and
## a car resting on the ground re-settles (wakes) when the suspension changes.
extends TestCase

const CAR_SCENE: String = "res://vehicles/prototype/prototype_car.tscn"
const KEY: String = "driving.suspension_rest_m"
const RAISE_M: float = 0.3

var _world: Node3D


func before_each() -> void:
	tick_budget = 600
	_world = Node3D.new()
	add_child(_world)
	ChassisFixture.build_ground(_world)


func after_each() -> void:
	Tuning.set_value(KEY, Tuning.config.default_value(KEY))
	_world.queue_free()
	await await_process_frames(1)


func test_mounts_stay_on_the_model_and_car_resettles() -> void:
	var car: ChassisPhysics = (load(CAR_SCENE) as PackedScene).instantiate() as ChassisPhysics
	car.position = Vector3(0.0, 1.2, 0.0)
	_world.add_child(car)
	await await_physics_frames(120)
	var visual: Node3D = car.get_node("Visual") as Node3D
	var trunk: Node3D = car.get_node("TrunkMount") as Node3D
	var before: Vector3 = trunk.position - visual.position
	var body_y: float = car.global_position.y
	Tuning.set_value(KEY, Tuning.get_float(KEY) + RAISE_M)
	var after: Vector3 = trunk.position - visual.position
	assert_true(before.distance_to(after) < 0.001,
			"TrunkMount keeps its place on the model (%s -> %s)" % [before, after])
	await await_physics_frames(120)
	assert_true(car.global_position.y > body_y + RAISE_M * 0.7,
			"resting body rises with the raised suspension (%.2f -> %.2f)" % [body_y,
			car.global_position.y])
