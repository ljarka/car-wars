## T-049: an oil slick sends a car that drives in into a short skid (yaw kick + lost grip) that
## wears off after `driving.oil_slip_s`; the same run without the slick stays straight. The
## Scrapyard Ring layout carries six point-symmetric slicks.
extends TestCase

var _world: Node3D = null


func before_each() -> void:
	tick_budget = 20000
	_world = Node3D.new()
	add_child(_world)


func after_each() -> void:
	_world.queue_free()


func test_slick_spins_the_car_then_grip_returns() -> void:
	var straight: float = await _run(false)
	var oiled: Dictionary = await _run_detail(true)
	assert_true(absf(straight) < 5.0, "no slick: stays straight (%.1f deg)" % straight)
	assert_true(absf(float(oiled["yaw"])) > 25.0, "slick: the car spins (%.1f deg)" % float(oiled["yaw"]))
	assert_true(bool(oiled["slipped"]), "slip timer started on entry")
	assert_true(bool(oiled["recovered"]), "grip back after the slip time")


func test_scrapyard_has_symmetric_slicks() -> void:
	var layout: Dictionary = ArenaRegistry.load_layout(ArenaRegistry.SCRAPYARD_RING)
	var slicks: Array[Vector3] = []
	for p: Variant in layout["prefabs"]:
		if str((p as Dictionary)["scene"]) == "oil_slick":
			slicks.append(LayoutSchema.vec3((p as Dictionary)["pos"]))
	assert_eq(slicks.size(), 6, "six slicks")
	for s: Vector3 in slicks:
		var mirror := Vector3(-s.x, s.y, -s.z)
		assert_true(slicks.any(func(o: Vector3) -> bool: return o.distance_to(mirror) < 0.01), "%s mirrored" % s)
	assert_true(LayoutSchema.validate(layout).is_empty(), "layout still valid")


func _run(with_slick: bool) -> float:
	var r: Dictionary = await _run_detail(with_slick)
	return float(r["yaw"])


func _run_detail(with_slick: bool) -> Dictionary:
	var holder := Node3D.new()
	_world.add_child(holder)
	ChassisFixture.build_ground(holder, 200.0)
	if with_slick:
		var slick: Node3D = (load(LayoutSchema.PREFABS["oil_slick"]) as PackedScene).instantiate() as Node3D
		slick.position = Vector3(0.9, 0.0, -14.0)
		holder.add_child(slick)
	var car: ChassisPhysics = VehicleRegistry.instantiate("prototype", 0)
	car.position = Vector3(0.0, 1.2, 0.0)
	holder.add_child(car)
	await await_physics_frames(10)
	car.queue_correction(CarState.from_transform(car.global_transform, Vector3(0.0, 0.0, -18.0), Vector3.ZERO), 1.0)
	var inp := PlayerInput.new()
	inp.throttle = 0.6
	var yaw0: float = car.global_rotation.y
	var slipped: bool = false
	var slip_end_frame: int = -1
	for i: int in 150:
		car.set_input(inp)
		await await_physics_frames(1)
		var left: float = car.get("_drive").slip_left_s
		if left > 0.0:
			slipped = true
		elif slipped and slip_end_frame < 0:
			slip_end_frame = i
	var out := {"yaw": rad_to_deg(angle_difference(yaw0, car.global_rotation.y)), "slipped": slipped,
		"recovered": slip_end_frame > 0}
	holder.queue_free()
	await await_physics_frames(2)
	return out
