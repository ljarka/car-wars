## T-057: on the frozen lake (`IceZone`) a car slides wide of the same turn on snow and needs longer
## to stop; grip returns once it leaves, and the zone keeps its book straight. Frost Pass is
## point-symmetric and its bridges clear the track.
extends TestCase

const ICE: String = "res://arenas/prefabs/ice_zone.tscn"

var _world: Node3D = null


func before_each() -> void:
	tick_budget = 20000
	_world = Node3D.new()
	add_child(_world)


func after_each() -> void:
	_world.queue_free()


func test_ice_slides_and_lengthens_braking() -> void:
	var snow: Dictionary = await _run(false)
	var ice: Dictionary = await _run(true)
	print("[T-057] side slip snow %.1f / ice %.1f m/s, braking snow %.1f / ice %.1f m" % [
		snow["slip"], ice["slip"], snow["brake"], ice["brake"]])
	assert_true(float(ice["slip"]) > float(snow["slip"]) * 1.35, "slides clearly more on ice")
	assert_true(float(ice["brake"]) > float(snow["brake"]) * 1.4, "brakes clearly longer on ice")
	assert_true(float(ice["up"]) > 0.7, "the slide does not flip the car")


func test_grip_returns_after_leaving() -> void:
	ChassisFixture.build_ground(_world, 200.0)
	var zone: IceZone = (load(ICE) as PackedScene).instantiate() as IceZone
	zone.size_m = Vector2(20.0, 20.0)
	_world.add_child(zone)
	var car: ChassisPhysics = _car(Vector3(0.0, 1.0, 0.0))
	await await_physics_frames(15)
	assert_eq(zone.cars_inside(), 1, "car on the ice")
	var drive: DriveModel = car.get("_drive") as DriveModel
	assert_eq(drive.ice_zones, 1, "chassis knows it is on ice")
	car.queue_correction(CarState.from_transform(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.0, 30.0)),
			Vector3.ZERO, Vector3.ZERO), 1.0)
	await await_physics_frames(6)
	assert_eq(zone.cars_inside(), 0, "zone empty")
	assert_eq(drive.ice_zones, 0, "grip back")


func test_frost_pass_layout_is_symmetric() -> void:
	var layout: Dictionary = ArenaRegistry.load_layout(ArenaRegistry.FROST_PASS)
	for key: String in ["pads", "props", "terrain"]:
		var all: Array[Vector3] = []
		for d: Dictionary in layout[key]:
			all.append(LayoutSchema.vec3(d["pos"]))
		for p: Vector3 in all:
			var mirror := Vector3(-p.x, p.y, -p.z)
			assert_true(all.any(func(o: Vector3) -> bool: return o.distance_to(mirror) < 0.02),
					"%s %s mirrored" % [key, p])


## Slip: peak sideways speed in a hard turn from 16 m/s. Brake: distance to stop from 16 m/s.
func _run(on_ice: bool) -> Dictionary:
	var holder := Node3D.new()
	_world.add_child(holder)
	ChassisFixture.build_ground(holder, 400.0)
	if on_ice:
		var zone: IceZone = (load(ICE) as PackedScene).instantiate() as IceZone
		zone.size_m = Vector2(300.0, 300.0)
		holder.add_child(zone)
	var car: ChassisPhysics = _car(Vector3(0.0, 1.0, 0.0), holder)
	await await_physics_frames(15)
	var inp := PlayerInput.new()
	var slip: float = 0.0
	var up: float = 1.0
	_launch(car)
	inp.throttle = 0.6
	inp.steer = 1.0
	for _i: int in 90:
		car.set_input(inp)
		await await_physics_frames(1)
		slip = maxf(slip, absf(car.linear_velocity.dot(car.global_transform.basis.x)))
		up = minf(up, car.global_transform.basis.y.y)
	_launch(car)
	await await_physics_frames(1)
	var from: Vector3 = car.global_position
	inp.throttle = -1.0
	inp.steer = 0.0
	for _i: int in 600:
		car.set_input(inp)
		await await_physics_frames(1)
		if car.forward_speed() < 1.0:
			break
	var brake: float = from.distance_to(car.global_position)
	holder.queue_free()
	await await_physics_frames(2)
	return {"slip": slip, "brake": brake, "up": up}


func _launch(car: ChassisPhysics) -> void:
	car.queue_correction(CarState.from_transform(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.7, 0.0)),
			Vector3(0.0, 0.0, -16.0), Vector3.ZERO), 1.0)


func _car(at: Vector3, parent: Node3D = _world) -> ChassisPhysics:
	var car: ChassisPhysics = VehicleRegistry.instantiate("prototype", 0)
	car.position = at
	parent.add_child(car)
	return car
