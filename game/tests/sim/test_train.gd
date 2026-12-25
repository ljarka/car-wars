## T-058: the Frost Pass train hits a car once per pass for half its HP and throws it clear of the
## track wherever it stands (open track, crossings, under the bridges, at the stations, by the
## tunnels), stops projectiles and lets a car lean on its side.
extends TestCase

const SPOTS_X: PackedFloat32Array = [-78.0, -65.0, -46.0, -35.0, -12.0, 0.0, 22.0, 46.0, 57.0, 68.0, 78.0]

var _arena: FrostPass = null
var _train: Train = null
var _cars: Array[ChassisPhysics] = []
var _hulls: Array[DamageHull] = []
var _train_hits: Dictionary = {}   # slot -> [damage of every hit by the train] (thrown cars also ram each other)


func before_each() -> void:
	tick_budget = 12000
	_arena = (load(ArenaRegistry.scene_path(ArenaRegistry.FROST_PASS)) as PackedScene).instantiate() as FrostPass
	add_child(_arena)
	_train = _arena.train
	Authority.sim_event.connect(_on_sim_event)


func after_each() -> void:
	for h: DamageHull in _hulls:
		h.teardown()
	_cars.clear()
	_hulls.clear()
	Authority.sim_event.disconnect(_on_sim_event)
	SlowMoDirector.cancel(&"test")
	_arena.queue_free()
	await await_process_frames(1)
	Authority.reset()


func _on_sim_event(kind: StringName, data: Dictionary) -> void:
	if kind == &"hit_confirmed" and str(data["source"]) == "train":
		var slot: int = int(data["target"])
		_train_hits[slot] = (_train_hits.get(slot, []) as Array) + [int(data["dmg"])]


func test_every_spot_and_heading_is_hit_once_and_thrown_clear() -> void:
	for x: float in SPOTS_X:
		_add_car(["crusher", "viper", "bruiser"][_cars.size() % 3], Vector3(x, 1.0, 0.0), 0.0)
	_train.setup(_cars, _hulls)
	for run: int in 8:
		await _pass_over(run % 2, float(run / 2) * 45.0, [0.0, 0.6, -1.2, 0.0][run / 2])


func _pass_over(pass_index: int, yaw: float, z: float) -> void:
	var s: TrainSchedule = _train.schedule
	for i: int in _cars.size():
		_hulls[i].reset_round()
		var at := Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Vector3(SPOTS_X[i], 0.8, z))
		_cars[i].queue_correction(CarState.from_transform(at, Vector3.ZERO, Vector3.ZERO), 1.0)
	_train.set("_hit_pass", {})
	_train_hits.clear()
	_start_before_pass(pass_index, 0.7)
	var inside: PackedInt32Array = PackedInt32Array()
	inside.resize(_cars.size())
	for _t: int in 60 * 13:
		await await_physics_frames(1)
		for i: int in _cars.size():
			var p: Vector3 = _cars[i].global_position
			var behind: float = (s.nose_x - p.x) * s.dir
			if s.running and absf(p.z) < 1.2 and p.y < 4.0 and behind > 3.0 and behind < TrainSchedule.LENGTH_M:
				inside[i] += 1
	for i: int in _cars.size():
		var car: ChassisPhysics = _cars[i]
		var where: String = "x=%.0f yaw=%.0f z=%.1f dir=%.0f -> %s" % [SPOTS_X[i], yaw, z, s.dir, car.global_position]
		assert_eq(_train_hits.get(i, []), [roundi(_hulls[i].max_hp * 0.5)], "one hit, half the HP: " + where)
		assert_true(absf(car.global_position.z) > 3.0, "off the track: " + where)
		assert_true(absf(car.global_position.x) < 82.0 and absf(car.global_position.z) < 82.0, "in the arena: " + where)
		assert_true(car.global_position.y < 6.5 and car.global_position.y > 0.0, "on the ground: " + where)
		assert_true(absf(car.global_position.x - SPOTS_X[i]) < 45.0, "not carried along: " + where)
		assert_true(inside[i] <= 20, "%d ticks inside the train: %s" % [inside[i], where])


func test_leaning_on_the_side_costs_nothing_and_shots_stop() -> void:
	_add_car("bruiser", Vector3(8.0, 1.0, 12.0), 0.0)
	_train.setup(_cars, _hulls)
	_start_before_pass(0, 0.1)
	while _train.schedule.nose_x < 14.0:
		await await_physics_frames(1)
	var q := PhysicsRayQueryParameters3D.create(Vector3(0.0, 1.5, 6.0), Vector3(0.0, 1.5, -6.0), ProjectilePool.WORLD_PROPS_MASK)
	assert_eq(_arena.get_world_3d().direct_space_state.intersect_ray(q).get("collider"), _train.get_node("Body"), "stops a shot")
	var inp := PlayerInput.new()
	inp.throttle = 1.0
	var min_z: float = INF
	while _train.schedule.running and _train.schedule.nose_x < 80.0:
		_cars[0].set_input(inp)
		await await_physics_frames(1)
		min_z = minf(min_z, _cars[0].global_position.z)
	assert_true(min_z < 4.5, "it reached the wagons (z %.2f)" % min_z)
	assert_true(min_z > 1.45, "and did not get in (z %.2f)" % min_z)
	assert_eq(_hulls[0].hp, _hulls[0].max_hp, "no damage from the side")


func test_car_on_the_roof_slides_off() -> void:
	_add_car("viper", Vector3(0.0, 5.2, 0.0), 90.0)
	_train.setup(_cars, _hulls)
	_start_before_pass(0, 0.0)
	while _train.schedule.nose_x < 20.0:
		_cars[0].queue_correction(CarState.from_transform(Transform3D(Basis(Vector3.UP, PI * 0.5),
				Vector3(0.0, 5.6, 0.0)), Vector3.ZERO, Vector3.ZERO), 1.0)
		await await_physics_frames(1)
	await await_physics_frames(90)
	assert_true(_train.schedule.running, "train still passing")
	assert_true(absf(_cars[0].global_position.z) > 2.0 and _cars[0].global_position.y < 3.0,
			"slid off the roof: %s" % _cars[0].global_position)


func test_cars_on_the_bridges_are_left_alone() -> void:
	_train_hits.clear()
	for x: float in [-48.0, -44.0, 44.0, 48.0]:
		_add_car(["crusher", "viper", "bruiser", "interceptor"][_cars.size()], Vector3(x, 6.2, signf(x)), 0.0)
	_train.setup(_cars, _hulls)
	await await_physics_frames(60)
	var rest: Array[Vector3] = []
	for car: ChassisPhysics in _cars:
		rest.append(car.global_position)
		assert_true(car.global_position.y > 5.0, "on the deck: %s" % car.global_position)
	for pass_index: int in 2:
		_start_before_pass(pass_index, 0.1)
		await await_physics_frames(60 * 13)
		for i: int in _cars.size():
			assert_true(_cars[i].global_position.distance_to(rest[i]) < 0.5,
					"pass %d, stays on the bridge: %s -> %s" % [pass_index, rest[i], _cars[i].global_position])
	assert_eq(_train_hits, {}, "no train hits on the bridge")


## Clock so that pass `pass_index` (0 = towards +X) starts `lead_s` from now.
func _start_before_pass(pass_index: int, lead_s: float) -> void:
	var s: TrainSchedule = _train.schedule
	var start: float = s.first_warning_s() + Tuning.get_float("train.warning_s")
	_train.clock_offset_s = 0.0
	_train.clock_offset_s = float(pass_index) * s.cycle_s() + start - lead_s - _train.clock_s()


func _add_car(id: String, at: Vector3, yaw: float) -> void:
	var car: ChassisPhysics = VehicleRegistry.instantiate(id, 0)
	car.position = at
	car.rotation_degrees.y = yaw
	_arena.add_child(car)
	var hull := DamageHull.new()
	_arena.add_child(hull)
	hull.setup(car, _hulls.size())
	_cars.append(car)
	_hulls.append(hull)
