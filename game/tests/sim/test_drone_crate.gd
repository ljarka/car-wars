## T-053 Drone Crate: a hovering car holds `driving.hover_height_m` over the ground with no wheel
## contact, keeps gliding with no throttle (hovercraft), turns on the spot, sinks no faster than
## `driving.hover_fall_mps` with no ground below (a roof jump), and when the flight time is up it
## switches back only once there is ground in reach. The pad is a `PickupManager` kind; Warsaw has
## one on the tower roof served by the car lift.
extends TestCase

var _world: Node3D = null


func before_each() -> void:
	tick_budget = 20000
	_world = Node3D.new()
	add_child(_world)


func after_each() -> void:
	Tuning.set_value("match.drone_duration_s", Tuning.config.default_value("match.drone_duration_s"))
	Tuning.save_now()
	_world.queue_free()
	await await_process_frames(1)


func test_hover_holds_its_height_off_the_wheels() -> void:
	var car: ChassisPhysics = await _spawn(Vector3(0.0, 1.2, 0.0))
	car.hovering = true
	await await_physics_frames(150)
	var want: float = Tuning.get_float("driving.hover_height_m")
	assert_true(absf(car.global_position.y - want) < 0.2, "holds %.2f m (at %.2f)" % [want, car.global_position.y])
	assert_eq(car.grounded_corners(), 0, "no wheel on the ground")
	assert_true(car.global_basis.y.dot(Vector3.UP) > 0.98, "level")
	assert_true(car.hover_has_ground(), "ground in reach")


func test_glides_with_no_throttle_and_turns_on_the_spot() -> void:
	var car: ChassisPhysics = await _spawn(Vector3(0.0, 1.2, 0.0))
	car.hovering = true
	await await_physics_frames(60)
	await _drive(car, 1.0, 0.0, 120)
	var top: float = car.forward_speed()
	assert_true(top > 12.0, "thrust builds speed (%.1f m/s)" % top)
	await _drive(car, 0.0, 0.0, 60)
	assert_true(car.forward_speed() > top * 0.6, "coasts on (%.1f of %.1f m/s)" % [car.forward_speed(), top])
	await _drive(car, -1.0, 0.0, 240)
	await _drive(car, 0.0, 0.0, 60)
	var yaw0: float = car.global_rotation.y
	await _drive(car, 0.0, 1.0, 60)
	var turned: float = absf(rad_to_deg(angle_difference(yaw0, car.global_rotation.y)))
	assert_true(turned > 45.0, "turns almost in place (%.0f deg in 1 s, %.1f m/s)" % [turned, car.forward_speed()])


func test_sinks_slowly_with_no_ground_below() -> void:
	var car: ChassisPhysics = await _spawn(Vector3(0.0, 30.0, 0.0))
	car.hovering = true
	var worst: float = 0.0
	var frames: int = 0
	while not car.hover_has_ground() and frames < 900:
		await await_physics_frames(1)
		worst = maxf(worst, -car.linear_velocity.y)
		frames += 1
	var cap: float = Tuning.get_float("driving.hover_fall_mps")
	assert_true(car.hover_has_ground(), "reached the ground (%d frames)" % frames)
	assert_true(worst <= cap * 1.05, "fall speed %.2f <= %.2f m/s" % [worst, cap])
	assert_true(frames > 300, "a long, slow descent (%d frames)" % frames)
	await await_physics_frames(90)
	assert_true(absf(car.global_position.y - Tuning.get_float("driving.hover_height_m")) < 0.3, "settles at hover height")


func test_flight_ends_only_over_ground() -> void:
	Tuning.set_value("match.drone_duration_s", 1.0)
	var car: ChassisPhysics = await _spawn(Vector3(0.0, 20.0, 0.0))
	var crate := DroneCrate.new()
	crate.setup(1)
	assert_true(crate.apply(car, 0), "crate applied")
	assert_true(car.hovering, "hovering")
	var cars: Array[ChassisPhysics] = [car]
	for _i: int in 90:
		await await_physics_frames(1)
		crate.tick(cars, 1.0 / 60.0)
	assert_eq(crate.time_left_s(0), 0.0, "time is up")
	assert_true(car.hovering, "still flying while no ground is in reach")
	var frames: int = 0
	while car.hovering and frames < 900:
		await await_physics_frames(1)
		crate.tick(cars, 1.0 / 60.0)
		frames += 1
	assert_false(car.hovering, "back to a car over the ground")
	assert_true(car.global_position.y < Tuning.get_float("driving.hover_reach_m") + 0.5, "close to the ground when it ends")


func test_pickup_manager_drone_pad() -> void:
	var car: ChassisPhysics = await _spawn(Vector3(0.0, 1.2, 0.0))
	var pm := PickupManager.new()
	_world.add_child(pm)
	pm.add_pad(DroneCrate.KIND, Vector3(30.0, 0.0, 0.0))
	var cars: Array[ChassisPhysics] = [car]
	pm.setup(cars, [] as Array[DamageHull], [] as Array[WeaponLoadout], [] as Array[BoostMeter])
	assert_true(pm.consume_pickup(0, 0), "drone pad consumed")
	assert_true(car.hovering, "car is a drone")
	assert_false(pm.pads[0].available, "pad respawning")
	pm.reset_round()
	assert_false(car.hovering, "round reset lands it")
	pm.teardown()


func test_education_town_tower_roof_has_the_drone_pad() -> void:
	var layout: Dictionary = ArenaRegistry.load_layout(ArenaRegistry.EDUCATION_TOWN)
	var roof: Array[Vector3] = []
	for p: Variant in layout["pads"]:
		if str((p as Dictionary)["kind"]) == DroneCrate.KIND:
			var pos: Vector3 = LayoutSchema.vec3((p as Dictionary)["pos"])
			if pos.y > 30.0:
				roof.append(pos)
	assert_eq(roof.size(), 1, "one rooftop drone pad")
	assert_true(roof[0].y > 30.0, "up on the tower roof (y %.1f)" % roof[0].y)
	assert_true(LayoutSchema.validate(layout, true).is_empty(), "layout valid")


func _spawn(at: Vector3) -> ChassisPhysics:
	ChassisFixture.build_ground(_world, 400.0)
	var car: ChassisPhysics = VehicleRegistry.instantiate("prototype", 0)
	car.position = at
	_world.add_child(car)
	await await_physics_frames(2)
	return car


func _drive(car: ChassisPhysics, throttle: float, steer: float, frames: int) -> void:
	var inp := PlayerInput.new()
	inp.throttle = throttle
	inp.steer = steer
	for _i: int in frames:
		car.set_input(inp)
		await await_physics_frames(1)
