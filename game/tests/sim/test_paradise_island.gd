## T-060 Paradise Island: the height-map ground is where the layout says it is, everything placed on
## the island stands on it, the lagoon slows a car that is dry again on the beach, and the reef ring
## stops a car on full throttle in every direction.
extends TestCase

const SEA_Y: float = -0.55

var _world: Node3D = null
var _layout: Dictionary = {}


func before_each() -> void:
	tick_budget = 9000
	Authority.reset()
	_world = Node3D.new()
	add_child(_world)
	_layout = ArenaRegistry.load_layout(ArenaRegistry.PARADISE_ISLAND)
	ArenaBuilder.build(_world, _layout)


func after_each() -> void:
	_world.queue_free()
	Authority.reset()


func test_everything_stands_on_the_height_map() -> void:
	await await_physics_frames(2)
	for list: String in ["pads", "props"]:
		for d: Dictionary in _layout[list]:
			var pos: Vector3 = LayoutSchema.vec3(d["pos"])
			var y: float = _ground_y(pos)
			assert_true(absf(y - pos.y) < 0.15, "%s %d at %.2f m, ground %.2f m" % [list, int(d["id"]), pos.y, y])
	var path: WaypointPath = ArenaBuilder.waypoints(_layout)
	for id: int in path.nodes:
		var p: Vector3 = path.nodes[id]
		assert_true(absf(_ground_y(p) - p.y) < 0.6, "waypoint %d at %.2f m, ground %.2f m" % [id, p.y, _ground_y(p)])
	assert_true(_ground_y(Vector3.ZERO) > 4.8, "the hill carries the Golden Crate")


func test_lagoon_slows_the_car_and_the_beach_is_dry() -> void:
	var ocean: Ocean = _world.find_child("Ocean", true, false) as Ocean
	var car: ChassisPhysics = ChassisFixture.spawn_car(_world, Vector3(20.0, 1.0, 62.0), 180.0)
	ChassisFixture.drive(car, 0)
	await await_physics_frames(60)
	assert_false(car.in_water(), "dry on the beach (y %.2f)" % car.global_position.y)
	ChassisFixture.drive(car, 1)
	var entered: bool = false
	for _i: int in 420:
		await await_physics_frames(1)
		entered = entered or car.in_water()
	assert_true(entered and car.in_water(), "wading in the lagoon at %s" % str(car.global_position))
	assert_eq(ocean.cars_inside(), 1, "the sea tracks the car")
	assert_true(car.global_position.y > SEA_Y - 0.9, "the sea bed carries the car (y %.2f)" % car.global_position.y)
	car.queue_correction(CarState.from_transform(Transform3D(Basis.IDENTITY, Vector3(20.0, 1.0, 62.0)),
			Vector3.ZERO, Vector3.ZERO), 1.0)
	ChassisFixture.drive(car, 0)
	await await_physics_frames(60)
	assert_false(car.in_water(), "dry again on land")


func test_reef_ring_stops_cars_all_around() -> void:
	var cars: Array[ChassisPhysics] = []
	for i: int in 12:
		var a: float = TAU * float(i) / 12.0
		var out := Vector3(sin(a), 0.0, cos(a))
		cars.append(ChassisFixture.spawn_car(_world, out * 76.0 + Vector3.UP * 0.4, rad_to_deg(a) + 180.0))
	for car: ChassisPhysics in cars:
		ChassisFixture.drive(car, 1)
	await await_physics_frames(480)
	for car: ChassisPhysics in cars:
		var p: Vector3 = car.global_position
		assert_true(Vector2(p.x, p.z).length() < 86.0 and p.y > -3.0, "car stayed inside the reef: %s" % str(p))


func _ground_y(at: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, 5.6, at.z), Vector3(at.x, -12.0, at.z), ArenaBuilder.LAYER_WORLD)
	var hit: Dictionary = _world.get_world_3d().direct_space_state.intersect_ray(q)
	return (hit["position"] as Vector3).y if not hit.is_empty() else -INF
