## Warsaw Bemowo car park doors (T-033): a roll-up `garage_door.glb` shutter lifts while a car is
## within `SceneryAnimator.DOOR_RANGE_M` and closes again when it leaves (visual only).
extends TestCase

var _world: Node3D = null


func before_each() -> void:
	tick_budget = 2000
	_world = Node3D.new()
	add_child(_world)


func after_each() -> void:
	_world.queue_free()
	await await_process_frames(1)


func test_doors_open_for_a_near_car_and_close_after() -> void:
	var arena: Node3D = (load(ArenaRegistry.scene_path(ArenaRegistry.WARSAW_BEMOWO)) as PackedScene).instantiate() as Node3D
	_world.add_child(arena)
	var anim: SceneryAnimator = null
	for n: Node in arena.find_children("*", "Node", true, false):
		if n is SceneryAnimator:
			anim = n as SceneryAnimator
	assert_true(anim != null and anim.doors.size() == 2, "two garage doors registered")
	var west: int = 0 if anim.doors[0].global_position.x < 0.0 else 1
	var car: ChassisPhysics = VehicleRegistry.instantiate(VehicleRegistry.BRUISER, 0)
	car.position = Vector3(-14.0, 1.2, -63.0)
	_world.add_child(car)
	await await_process_frames(90)
	assert_true(anim.door_open(west) > 0.95, "west door open for the car inside (%.2f)" % anim.door_open(west))
	assert_true(anim.door_open(1 - west) < 0.05, "east door stays shut (%.2f)" % anim.door_open(1 - west))
	assert_true(anim.doors[west].position.y > 3.0 and anim.doors[west].scale.y < 0.1,
			"shutter rolled up into the housing")
	car.global_position = Vector3(62.0, 5.6, 40.0)
	await await_process_frames(120)
	assert_true(anim.door_open(west) < 0.05, "closes when the car leaves (%.2f)" % anim.door_open(west))
