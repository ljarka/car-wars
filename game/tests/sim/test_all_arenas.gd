## T-016 / T-016b / T-033: loads all 5 registered arenas (Desert Canyon, Scrapyard Ring, Rooftop
## Helipad, Prairie Farm, Warsaw Bemowo), validates the §7.1 contract (spawns, pads, unique prop_ids < 48, waypoint
## connectivity), drives every directed waypoint edge on Scrapyard Ring, Rooftop Helipad, Prairie
## Farm and Warsaw Bemowo (car park, courtyard ramp), verifies Rooftop guardrail break + fall-off + respawn, and runs a 10 s drive on
## each arena without physics anomalies.
extends TestCase

const ALL_ARENAS: PackedStringArray = [
	ArenaRegistry.DESERT_CANYON, ArenaRegistry.SCRAPYARD_RING,
	ArenaRegistry.ROOFTOP_HELIPAD, ArenaRegistry.PRAIRIE_FARM, ArenaRegistry.FROST_PASS,
	ArenaRegistry.PARADISE_ISLAND,
]

var _world: Node3D = null
var _rig: CombatRig = null


func before_each() -> void:
	tick_budget = 60000
	Authority.reset()
	_world = Node3D.new()
	add_child(_world)
	Tuning.set_value("slowmo.impact_scale", 1.0)


func after_each() -> void:
	if _rig != null and is_instance_valid(_rig):
		_rig.teardown()
	_rig = null
	_world.queue_free()
	Tuning.set_value("slowmo.impact_scale", Tuning.config.default_value("slowmo.impact_scale"))
	SlowMoDirector.cancel(&"test")
	Authority.reset()


func test_all_arenas_match_contract() -> void:
	var ids: PackedStringArray = ArenaRegistry.ids()
	for id: String in ALL_ARENAS:
		assert_true(ids.has(id), "%s registered" % id)
	for id: String in ALL_ARENAS:
		var layout: Dictionary = ArenaRegistry.load_layout(id)
		var problems: PackedStringArray = LayoutSchema.validate(layout)
		assert_true(problems.is_empty(), "%s valid: %s" % [id, "; ".join(problems)])
		assert_eq(ArenaBuilder.spawn_points(layout).size(), 2, "%s has 2 spawns" % id)
		var props: Array[Dictionary] = ArenaBuilder.prop_specs(layout)
		assert_true(props.size() <= LayoutSchema.MAX_PROPS, "%s props <= 48" % id)
		var seen: Dictionary = {}
		for p: Dictionary in props:
			var pid: int = int(p["id"])
			assert_true(pid >= 0 and pid < LayoutSchema.MAX_PROPS and not seen.has(pid),
					"%s prop_id %d unique < 48" % [id, pid])
			seen[pid] = true
		var path: WaypointPath = ArenaBuilder.waypoints(layout)
		assert_true(path.nodes.size() >= LayoutSchema.MIN_WAYPOINTS, "%s >= 16 waypoints" % id)
		assert_true(path.is_strongly_connected(), "%s waypoint graph strongly connected" % id)
		var scene: Node3D = (load(ArenaRegistry.scene_path(id)) as PackedScene).instantiate() as Node3D
		_world.add_child(scene)
		await await_physics_frames(2)
		assert_true(scene.get_node_or_null("Arena") != null, "%s built Arena node" % id)
		scene.queue_free()
		await await_physics_frames(2)


func test_scrapyard_ring_every_waypoint_edge_drivable() -> void:
	await _drive_every_edge(ArenaRegistry.SCRAPYARD_RING)


func test_rooftop_helipad_every_waypoint_edge_drivable() -> void:
	await _drive_every_edge(ArenaRegistry.ROOFTOP_HELIPAD)


func test_prairie_farm_every_waypoint_edge_drivable() -> void:
	await _drive_every_edge(ArenaRegistry.PRAIRIE_FARM)


func test_frost_pass_every_waypoint_edge_drivable() -> void:
	await _drive_every_edge(ArenaRegistry.FROST_PASS)


func test_paradise_island_every_waypoint_edge_drivable() -> void:
	await _drive_every_edge(ArenaRegistry.PARADISE_ISLAND)


func test_rooftop_guardrail_break_fall_off_and_respawn() -> void:
	var arena: RooftopHelipad = (load(ArenaRegistry.scene_path(ArenaRegistry.ROOFTOP_HELIPAD)) as PackedScene).instantiate() as RooftopHelipad
	_world.add_child(arena)
	var spawns: Array[Transform3D] = ArenaBuilder.spawn_points(arena.layout)
	var car: ChassisPhysics = _car("prototype", 0, Vector3(0.0, 1.2, -56.0), 0.0)
	_rig = CombatRig.new()
	_world.add_child(_rig)
	_rig.setup([car], [BoostMeter.new(Tuning.config)], ArenaBuilder.pad_specs(arena.layout),
			5, null, ArenaBuilder.prop_specs(arena.layout))
	arena.setup_hazards([car], _rig.hulls, spawns)
	await await_physics_frames(10)
	var north_rail: BreakableGuardrail = _rig.props[3] as BreakableGuardrail  # id 3 at (0, 0, -73.8)
	assert_true(north_rail != null and not north_rail.destroyed, "north center guardrail intact")
	var fast: float = Tuning.get_float("weapons.guardrail_break_speed_mps") + 8.0
	car.queue_correction(CarState.from_transform(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.2, -62.0)),
			Vector3(0.0, 0.0, -fast), Vector3.ZERO), 1.0)
	var hp0: int = _rig.hulls[0].hp
	var inp := PlayerInput.new()
	inp.throttle = 1.0
	for _i: int in 300:
		car.set_input(inp)
		await await_physics_frames(1)
		if arena.fall_off_zone.respawns >= 1:
			break
	assert_true(north_rail.destroyed, "fast car broke the rooftop guardrail")
	assert_true(arena.fall_off_zone.respawns >= 1, "car fell off the roof and respawned")
	assert_eq(_rig.hulls[0].hp, hp0 - Tuning.get_int("weapons.rooftop_fall_damage"), "fall damage applied")
	assert_true(_rig.hulls[0].invulnerable, "respawn invulnerability active")
	await await_physics_frames(3)
	assert_true(car.global_position.distance_to(spawns[1].origin) < 2.5,
			"respawned at nearest (north) spawn (dist %.2f)" % car.global_position.distance_to(spawns[1].origin))


func test_ten_second_drive_on_all_four_arenas() -> void:
	for id: String in ALL_ARENAS:
		var holder := Node3D.new()
		_world.add_child(holder)
		var layout: Dictionary = ArenaRegistry.load_layout(id)
		ArenaBuilder.build(holder, layout)
		var spawns: Array[Transform3D] = ArenaBuilder.spawn_points(layout)
		var path: WaypointPath = ArenaBuilder.waypoints(layout)
		var car: ChassisPhysics = VehicleRegistry.instantiate("prototype", 0)
		car.transform = spawns[0]
		holder.add_child(car)
		await await_physics_frames(10)
		var follower := WaypointFollower.new(path)
		var a_id: int = path.nearest_node(spawns[0].origin)
		var w_id: int = path.nearest_node(Vector3(-36.0, 0.0, 0.0))
		var b_id: int = path.nearest_node(spawns[1].origin)
		var e_id: int = path.nearest_node(Vector3(36.0, 0.0, 0.0))
		var route: PackedInt32Array = path.find_path(a_id, w_id)
		route.append_array(path.find_path(w_id, b_id))
		route.append_array(path.find_path(b_id, e_id))
		route.append_array(path.find_path(e_id, a_id))
		follower.set_route(route)
		var max_speed: float = 0.0
		var fell_through: bool = false
		var flipped: bool = false
		for _tick: int in 600:  # 10 s at 60 Hz
			car.set_input(follower.next_input(car, 1.0 / 60.0))
			await await_physics_frames(1)
			max_speed = maxf(max_speed, car.linear_velocity.length())
			if car.global_position.y < -3.0 or not car.global_position.is_finite():
				fell_through = true
				break
			if car.global_transform.basis.y.y < 0.2:
				flipped = true
		assert_false(fell_through, "%s 10 s drive stayed on the arena" % id)
		assert_false(flipped, "%s 10 s drive did not flip" % id)
		assert_true(max_speed > 8.0 and max_speed < 60.0, "%s sane peak speed (%.1f m/s)" % [id, max_speed])
		holder.queue_free()
		await await_physics_frames(3)


## T-045: a terrain `hill` is solid at its crest height and a car can drive up the long
## east run and over the top without flipping.
func test_sledding_hill_collides_and_is_drivable() -> void:
	var holder := Node3D.new()
	_world.add_child(holder)
	var hill: Dictionary = {"type": "hill", "pos": [0.0, 0.0, 0.0], "size": [48.0, 6.0, 32.0],
		"crest": [-6.0, 0.0], "material": "grass"}
	var layout: Dictionary = {"id": "arena:test_hill", "size_m": [140, 140],
		"ground": {"size_m": 200, "material": "ground"}, "terrain": [hill]}
	ArenaBuilder.build(holder, layout)
	await await_physics_frames(2)
	var base: Vector3 = LayoutSchema.vec3(hill["pos"])
	var size: Vector3 = LayoutSchema.vec3(hill["size"])
	var crest: Vector3 = base + Vector3(float(hill["crest"][0]), 0.0, float(hill["crest"][1]))
	var space: PhysicsDirectSpaceState3D = holder.get_world_3d().direct_space_state
	var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(
			crest + Vector3.UP * 20.0, crest + Vector3.DOWN * 5.0, ArenaBuilder.LAYER_WORLD))
	assert_false(hit.is_empty(), "ray hits the hill crest")
	if not hit.is_empty():
		assert_true(absf((hit["position"] as Vector3).y - (base.y + size.y)) < 0.15,
				"crest collision at %.2f m (want %.2f)" % [(hit["position"] as Vector3).y, base.y + size.y])
	var car: ChassisPhysics = VehicleRegistry.instantiate("prototype", 0)
	holder.add_child(car)
	var start := Vector3(base.x + size.x * 0.5 + 8.0, base.y + 1.0, crest.z)
	car.queue_correction(CarState.from_transform(Transform3D(Basis.looking_at(Vector3.LEFT, Vector3.UP), start),
			Vector3.ZERO, Vector3.ZERO), 1.0)
	await await_physics_frames(3)
	var inp := PlayerInput.new()
	inp.throttle = 1.0
	var top: float = -INF
	var flipped: bool = false
	for _i: int in 420:
		car.set_input(inp)
		await await_physics_frames(1)
		top = maxf(top, car.global_position.y)
		if car.global_transform.basis.y.y < 0.2:
			flipped = true
		if car.global_position.x < base.x - size.x * 0.5 - 4.0:
			break
	assert_true(top > base.y + size.y - 0.5, "car climbed the hill (peak y %.2f)" % top)
	assert_true(car.global_position.x < crest.x, "car went over the crest (x %.1f)" % car.global_position.x)
	assert_false(flipped, "car did not flip on the hill")
	holder.queue_free()
	await await_physics_frames(2)


func _drive_every_edge(arena_id: String) -> void:
	var holder := Node3D.new()
	_world.add_child(holder)
	var layout: Dictionary = ArenaRegistry.load_layout(arena_id)
	ArenaBuilder.build(holder, layout)
	var path: WaypointPath = ArenaBuilder.waypoints(layout)
	var spawns: Array[Transform3D] = ArenaBuilder.spawn_points(layout)
	var car: ChassisPhysics = VehicleRegistry.instantiate("prototype", 0)
	car.transform = spawns[0]
	holder.add_child(car)
	await await_physics_frames(10)
	var follower := WaypointFollower.new(path)
	var failed: PackedStringArray = PackedStringArray()
	var edges: Array[Dictionary] = path.edges()
	for e: Dictionary in edges:
		var a: Vector3 = path.nodes[e["a"]]
		var b: Vector3 = path.nodes[e["b"]]
		var dir: Vector3 = Vector3(b.x - a.x, 0.0, b.z - a.z).normalized()
		var xf := Transform3D(Basis.looking_at(dir, Vector3.UP), a + Vector3.UP * 1.0)
		car.queue_correction(CarState.from_transform(xf, Vector3.ZERO, Vector3.ZERO), 1.0)
		await await_physics_frames(3)
		follower.set_route(PackedInt32Array([int(e["b"])]))
		var limit: int = roundi((a.distance_to(b) / 5.0 + 5.0) * 60.0)
		var ok: bool = false
		for _i: int in limit:
			car.set_input(follower.next_input(car, 1.0 / 60.0))
			await await_physics_frames(1)
			if follower.is_done():
				ok = b.y < 1.0 or car.global_position.y > b.y - 0.6
				break
		car.set_input(PlayerInput.new())
		if not ok:
			failed.append("%d->%d (%s)" % [e["a"], e["b"], e["type"]])
	assert_true(edges.size() >= 40, "%s directed edges driven: %d" % [arena_id, edges.size()])
	assert_true(failed.is_empty(), "%s edges failed: %s" % [arena_id, ", ".join(failed)])
	holder.queue_free()
	await await_physics_frames(2)


func _car(id: String, slot: int, at: Vector3, yaw: float) -> ChassisPhysics:
	var car: ChassisPhysics = VehicleRegistry.instantiate(id, slot)
	car.position = at
	car.rotation_degrees = Vector3(0.0, yaw, 0.0)
	_world.add_child(car)
	return car
