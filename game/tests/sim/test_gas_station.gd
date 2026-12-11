## T-048: the destructible gas station walks the car's five damage stages under weapon damage,
## takes ram and nearby-barrel damage, blows up at 0 HP (hurts and throws a nearby car, chains its
## pump, swaps to the ruin, keeps only the low office collider), resets per round; a Guest-style
## listener sums the batched `prop_hit` events into the same stage; the Desert layout puts both
## stations inside the walls with pumps under their canopies.
extends TestCase

var _world: Node3D = null
var _rig: CombatRig = null
var _events: Array[Dictionary] = []


func before_each() -> void:
	tick_budget = 30000
	Authority.reset()
	_events.clear()
	Authority.sim_event.connect(_on_event)
	_world = Node3D.new()
	add_child(_world)


func after_each() -> void:
	Authority.sim_event.disconnect(_on_event)
	if _rig != null and is_instance_valid(_rig):
		_rig.teardown()
	_rig = null
	_world.queue_free()
	Authority.reset()


func test_stages_blast_chain_ruin_and_reset() -> void:
	ChassisFixture.build_ground(_world, 200.0)
	var victim: ChassisPhysics = _car(0, Vector3(0.0, 1.2, 14.0))
	var far: ChassisPhysics = _car(1, Vector3(0.0, 1.2, 60.0))
	_make_rig([victim, far], [
		{"id": 0, "kind": "gas_station", "pos": Vector3.ZERO, "yaw_deg": 0.0},
		{"id": 1, "kind": "gas_pump", "pos": Vector3(-2.4, 0.2, 3.0)},
	])
	await await_physics_frames(10)
	var st: DestructibleStation = _rig.props[0]
	var max_hp: int = st.max_hp
	assert_eq(st.stage, DamageVfx.Stage.CLEAN, "starts clean")
	var seen: Array[int] = []
	while st.hp > 1:
		st.apply_prop_damage(mini(7, st.hp - 1), "test")
		if not seen.has(st.stage):
			seen.append(st.stage)
	assert_eq(seen, [DamageVfx.Stage.CLEAN, DamageVfx.Stage.LIGHT, DamageVfx.Stage.SMOKING, DamageVfx.Stage.BURNING],
			"walks the stages in order")
	assert_true(st.visual.fire_emitting() and st.visual.smoke_emitting(), "burning: fire and smoke")
	var summed: int = 0
	for e: Dictionary in _events:
		if e["kind"] == &"prop_hit" and int(e["data"]["prop_id"]) == 0:
			summed += int(e["data"]["dmg"])
			assert_true(SimEventSchema.validate(&"prop_hit", e["data"]).is_empty(), "prop_hit passes the schema")
	assert_eq(DestructibleStation.stage_for(max_hp - summed, max_hp), DamageVfx.Stage.BURNING,
			"a Guest summing the batched hits lands on the same stage")
	assert_true(summed < max_hp - 1 and summed > max_hp - 1 - DestructibleStation.HIT_BATCH, "batched, little left pending")
	var hp0: int = _rig.hulls[0].hp
	var hp_far: int = _rig.hulls[1].hp
	st.apply_prop_damage(5, "test")
	assert_true(st.destroyed and st.is_presented_destroyed(), "0 HP blows it up")
	assert_eq(st.stage, DamageVfx.Stage.WRECKED, "wrecked stage")
	assert_true(st.visual.ruin_visible(), "ruin shown")
	assert_near(StationVisual.fall_pose(0.0).origin.y, 5.0, 0.001, "deck starts at canopy height")
	var rest_y: float = StationVisual.fall_pose(1.0).origin.y
	assert_true(rest_y > 0.4 and rest_y < 0.9, "deck rests on the ground (centre y %.2f)" % rest_y)
	for i: int in 11:
		var y: float = StationVisual.fall_pose(i / 10.0).origin.y
		assert_true(y <= 5.0 and y >= rest_y - 0.001, "no float above / sink below (%.2f)" % y)
	assert_true(_rig.hulls[0].hp < hp0 - 20, "nearby car hurt (%d -> %d)" % [hp0, _rig.hulls[0].hp])
	assert_eq(_rig.hulls[1].hp, hp_far, "far car untouched")
	await await_physics_frames(40)
	assert_true(_rig.props[1].destroyed, "its pump went up in the chain")
	assert_true(victim.linear_velocity.length() > 2.0 or victim.global_position.z > 15.0, "car thrown by the blast")
	var space: PhysicsDirectSpaceState3D = _world.get_world_3d().direct_space_state
	var post_ray := PhysicsRayQueryParameters3D.create(Vector3(-7.5, 3.5, 12.0), Vector3(-7.5, 3.5, -12.0), 1)
	assert_true(space.intersect_ray(post_ray).is_empty() or (space.intersect_ray(post_ray)["position"] as Vector3).z < -0.9,
			"canopy posts no longer solid")
	var low := PhysicsRayQueryParameters3D.create(Vector3(5.0, 1.0, 12.0), Vector3(5.0, 1.0, -12.0), 1)
	assert_false(space.intersect_ray(low).is_empty(), "the ruined office still blocks")
	_rig.reset_round()
	await await_physics_frames(3)
	assert_false(st.destroyed or st.is_presented_destroyed(), "standing again after reset")
	assert_eq(st.hp, max_hp, "full HP after reset")
	assert_eq(st.stage, DamageVfx.Stage.CLEAN, "clean after reset")


func test_ram_and_nearby_barrel_damage() -> void:
	ChassisFixture.build_ground(_world, 200.0)
	var car: ChassisPhysics = _car(0, Vector3(5.0, 1.2, 14.0))
	_make_rig([car], [
		{"id": 0, "kind": "gas_station", "pos": Vector3.ZERO, "yaw_deg": 0.0},
		{"id": 1, "kind": "fuel_barrel", "pos": Vector3(12.0, 0.0, -4.0)},
	])
	await await_physics_frames(10)
	var st: DestructibleStation = _rig.props[0]
	car.queue_correction(CarState.from_transform(car.global_transform, Vector3(0.0, 0.0, -18.0), Vector3.ZERO), 1.0)
	var inp := PlayerInput.new()
	inp.throttle = 1.0
	for _i: int in 90:
		car.set_input(inp)
		await await_physics_frames(1)
	assert_true(st.hp < st.max_hp, "a fast ram hurts it (%d)" % st.hp)
	assert_true(car.global_position.z > -1.0, "the office is solid (car z %.1f)" % car.global_position.z)
	var hp1: int = st.hp
	_rig.props[1].apply_prop_damage(999, "test")
	assert_true(st.hp < hp1, "a barrel going off beside it hurts it (%d -> %d)" % [hp1, st.hp])


func test_desert_stations_inside_the_walls() -> void:
	var layout: Dictionary = ArenaRegistry.load_layout(ArenaRegistry.DESERT_CANYON)
	var stations: Array = []
	var pumps: Array = []
	for p: Variant in layout["props"]:
		var d: Dictionary = p
		if str(d["kind"]) == "gas_station":
			stations.append(LayoutSchema.vec3(d["pos"]))
		elif str(d["kind"]) == "gas_pump":
			pumps.append(LayoutSchema.vec3(d["pos"]))
	assert_eq(stations.size(), 2, "two stations")
	for s: Vector3 in stations:
		assert_true(absf(s.x) + 11.0 < 82.0 and absf(s.z) + 8.0 < 82.0, "station %s inside the walls" % s)
		var near: int = pumps.filter(func(q: Vector3) -> bool: return q.distance_to(s) < 8.0).size()
		assert_eq(near, 2, "two pumps under the canopy of %s" % s)
	for s: Variant in layout["scenery"]:
		assert_false(str((s as Dictionary)["scene"]).contains("gas_station"), "no scenery station left")


func _car(slot: int, at: Vector3) -> ChassisPhysics:
	var car: ChassisPhysics = VehicleRegistry.instantiate("prototype", slot)
	car.position = at
	_world.add_child(car)
	return car


func _make_rig(cars: Array[ChassisPhysics], props: Array[Dictionary]) -> void:
	var meters: Array[BoostMeter] = []
	for _c: ChassisPhysics in cars:
		meters.append(BoostMeter.new(Tuning.config))
	_rig = CombatRig.new()
	_world.add_child(_rig)
	_rig.setup(cars, meters, [], 5, null, props)


func _on_event(kind: StringName, data: Dictionary) -> void:
	_events.append({"kind": kind, "data": data})
