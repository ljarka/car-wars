## Cars that come back mid-round never land inside another one (`SpawnPicker`): falling where the
## nearest spawn is taken gives the next free one, also when two cars fall in the same tick.
extends TestCase

const POINTS: Array[Vector3] = [Vector3(-2.6, 1.2, 14), Vector3(2.6, 1.2, 14), Vector3(2.6, 1.2, -14), Vector3(-2.6, 1.2, -14)]

var _world: Node3D = null
var _cars: Array[ChassisPhysics] = []
var _zone: FallOffZone = null
var _spawns: Array[Transform3D] = []


func before_each() -> void:
	_world = Node3D.new()
	add_child(_world)
	ChassisFixture.build_ground(_world, 40.0)  # pit beyond 20 m
	_cars.clear()
	_spawns.clear()
	for p: Vector3 in POINTS:
		_spawns.append(Transform3D(Basis.IDENTITY, p))
		_cars.append(ChassisFixture.spawn_car(_world, p, 0.0, "prototype"))
	_zone = FallOffZone.new()
	_world.add_child(_zone)
	_zone.position = Vector3(0.0, -15.0, 0.0)
	_zone.setup(_cars, [] as Array[DamageHull], _spawns, Vector3(400.0, 10.0, 400.0))


func after_each() -> void:
	_world.queue_free()
	Authority.reset()


func test_occupied_spawn_is_skipped() -> void:
	_put(0, Vector3(0.0, 1.2, 0.0))
	_put(1, Vector3(-2.6, 1.2, 14.0))  # car 1 waits on car 0's spawn
	await await_physics_frames(20)
	_put(0, Vector3(-35.0, 1.0, 14.0))
	await _fall(1)
	assert_true(_cars[0].global_position.distance_to(POINTS[1]) < 1.5, "the free spawn next to it")
	_assert_apart()


func test_two_cars_falling_together_get_two_spawns() -> void:
	await await_physics_frames(20)
	_put(0, Vector3(-35.0, 1.0, 10.0))
	_put(1, Vector3(-35.0, 1.0, 18.0))
	await _fall(2)
	_assert_apart()


func _put(slot: int, at: Vector3) -> void:
	_cars[slot].queue_correction(CarState.from_transform(Transform3D(Basis.IDENTITY, at),
			Vector3.ZERO, Vector3.ZERO), 1.0)


func _fall(count: int) -> void:
	for _i: int in 300:
		await await_physics_frames(1)
		if _zone.respawns >= count:
			break
	assert_eq(_zone.respawns, count, "fell off")
	await await_physics_frames(30)


func _assert_apart() -> void:
	for a: int in _cars.size():
		assert_true(_cars[a].global_position.y < 1.4, "car %d stands on the ground" % a)
		for b: int in a:
			assert_true(_cars[a].global_position.distance_to(_cars[b].global_position) > 3.0, "cars %d and %d apart" % [a, b])
