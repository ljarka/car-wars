## T-015: Desert Canyon layout contract + validation, every waypoint edge driven by the prototype,
## barrels (touch detonation without slowing the car, chain AoE, Bass Quake, reset), guardrails
## (solid when slow, broken before contact when fast), fall-off respawn (KO at low HP, a Crusher
## falling with a victim: victim released without fall damage, Crusher penalised).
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
	Tuning.set_value("slowmo.impact_scale", 1.0)


func after_each() -> void:
	Authority.sim_event.disconnect(_on_event)
	if _rig != null and is_instance_valid(_rig):
		_rig.teardown()
	_rig = null
	_world.queue_free()
	Tuning.set_value("slowmo.impact_scale", Tuning.config.default_value("slowmo.impact_scale"))
	SlowMoDirector.cancel(&"test")
	Authority.reset()


func test_layout_contract_and_validation() -> void:
	var layout: Dictionary = ArenaRegistry.load_layout(ArenaRegistry.DESERT_CANYON)
	var problems: PackedStringArray = LayoutSchema.validate(layout)
	assert_true(problems.is_empty(), "Desert Canyon layout valid: %s" % "; ".join(problems))
	assert_eq(ArenaBuilder.spawn_points(layout).size(), 2)
	assert_true(ArenaBuilder.prop_specs(layout).size() <= 48)
	var bad: Dictionary = layout.duplicate(true)
	(bad["props"] as Array).append((bad["props"] as Array)[0].duplicate())
	(bad["waypoints"]["edges"] as Array).append({"a": 0, "b": 999, "type": "drive"})
	bad["waypoints"]["nodes"].append({"id": 50, "pos": [0, 0, 0]})  # unreachable node
	var found: String = "; ".join(LayoutSchema.validate(bad))
	assert_true(found.contains("not unique"), "duplicate prop id caught")
	assert_true(found.contains("bad waypoint edge"), "dangling edge caught")
	assert_true(found.contains("not strongly connected"), "unreachable node caught")


func test_prototype_drives_every_waypoint_edge() -> void:
	var layout: Dictionary = ArenaRegistry.load_layout(ArenaRegistry.DESERT_CANYON)
	ArenaBuilder.build(_world, layout)
	var path: WaypointPath = ArenaBuilder.waypoints(layout)
	var car: ChassisPhysics = _car("prototype", 0, Vector3(0.0, 1.2, 50.0), 0.0)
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
				ok = b.y < 1.0 or car.global_position.y > b.y - 0.6  # really on the plateau
				break
		car.set_input(PlayerInput.new())
		if not ok:
			failed.append("%d->%d (%s)" % [e["a"], e["b"], e["type"]])
	assert_true(edges.size() >= 40, "directed edges driven: %d" % edges.size())
	assert_true(failed.is_empty(), "edges not completed in time: %s" % ", ".join(failed))


func test_barrel_touch_detonates_without_slowing_the_car() -> void:
	_flat()
	var car: ChassisPhysics = _car("prototype", 0, Vector3(0.0, 1.2, 0.0), 0.0)
	_make_rig([car], [{"id": 0, "kind": "fuel_barrel", "pos": Vector3(0.0, 0.0, -22.0)}])
	await await_physics_frames(10)
	var barrel: DestructibleProp = _rig.props[0]
	var speeds: Array[float] = []
	var inp := PlayerInput.new()
	inp.throttle = 1.0
	for _i: int in 240:
		car.set_input(inp)
		await await_physics_frames(1)
		if barrel.destroyed:
			break
		speeds.append(-car.linear_velocity.z)
	assert_true(barrel.destroyed, "driving into the barrel detonated it")
	assert_true(speeds.size() > 4 and speeds[-1] >= speeds[-4] * 0.97,
			"not slowed before the blast (%.1f -> %.1f m/s)" % [speeds[-4], speeds[-1]])
	_rig.reset_round()
	await await_physics_frames(3)
	assert_false(barrel.destroyed or barrel.is_presented_destroyed(), "barrel back after reset")


func test_chain_aoe_and_bass_quake_detonation() -> void:
	_flat()
	var bruiser: ChassisPhysics = _car("bruiser", 0, Vector3(0.0, 1.4, 20.0), 0.0)
	var victim: ChassisPhysics = _car("crusher", 1, Vector3(3.0, 1.4, -3.0), 90.0)
	_make_rig([bruiser, victim], [
		{"id": 0, "kind": "fuel_barrel", "pos": Vector3(0.0, 0.0, 0.0)},
		{"id": 1, "kind": "fuel_barrel", "pos": Vector3(3.0, 0.0, 0.0)},
		{"id": 2, "kind": "fuel_barrel", "pos": Vector3(6.0, 0.0, 0.0)},
		{"id": 3, "kind": "fuel_barrel", "pos": Vector3(40.0, 0.0, 0.0)},
		{"id": 4, "kind": "fuel_barrel", "pos": Vector3(0.0, 0.0, 26.0)},
	])
	await await_physics_frames(20)
	var hp0: int = _rig.hulls[1].hp
	_rig.props[0].apply_prop_damage(999, "test")
	assert_true(_rig.props[0].destroyed and not _rig.props[1].destroyed, "neighbour waits for the chain delay")
	await await_physics_frames(roundi(Tuning.get_int("weapons.prop_chain_delay_ms") / 1000.0 * 60.0) * 2 + 4)
	assert_true(_rig.props[1].destroyed and _rig.props[2].destroyed, "chain reached both neighbours")
	assert_false(_rig.props[3].destroyed, "far barrel untouched")
	assert_true(hp0 - _rig.hulls[1].hp > Tuning.get_int("weapons.barrel_damage"), "car hit by 2+ blasts")
	_rig.loadouts[0].add_charges(1)
	var press := PlayerInput.new()
	press.special_counter = 1
	_rig.step_slot(0, press, PlayerInput.new(), 1.0 / 60.0)
	assert_true(_rig.props[4].destroyed, "Bass Quake detonated the barrel in its radius")


func test_guardrail_solid_when_slow_breaks_when_fast() -> void:
	_flat()
	var car: ChassisPhysics = _car("prototype", 0, Vector3(0.0, 1.2, 0.0), 0.0)
	_make_rig([car], [{"id": 0, "kind": "guardrail", "pos": Vector3(0.0, 0.0, -8.0), "length_m": 10.0}])
	await await_physics_frames(10)
	var rail: BreakableGuardrail = _rig.props[0]
	car.queue_correction(CarState.from_transform(car.global_transform, Vector3(0.0, 0.0, -6.0), Vector3.ZERO), 1.0)
	await await_physics_frames(90)
	assert_false(rail.destroyed, "slow car does not break the rail")
	assert_true(car.global_position.z > -8.0, "slow car stopped by the rail (z %.2f)" % car.global_position.z)
	var fast: float = Tuning.get_float("weapons.guardrail_break_speed_mps") + 6.0
	car.queue_correction(CarState.from_transform(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.2, 4.0)),
			Vector3(0.0, 0.0, -fast), Vector3.ZERO), 1.0)
	var inp := PlayerInput.new()
	inp.throttle = 1.0
	var v_before: float = 0.0
	for _i: int in 60:
		car.set_input(inp)
		await await_physics_frames(1)
		if not rail.destroyed:
			v_before = -car.linear_velocity.z
	assert_true(rail.destroyed, "fast car broke the rail")
	assert_true(car.global_position.z < -12.0, "fast car went through (z %.2f)" % car.global_position.z)
	assert_true(-car.linear_velocity.z > v_before * 0.85, "not stopped by the rail (%.1f m/s)" % -car.linear_velocity.z)


## T-047: a Warsaw lamp post stops a slow car; a fast one knocks it over (it topples away) and
## keeps going; it stands again after a round reset.
func test_lamp_post_solid_when_slow_knocked_down_when_fast() -> void:
	_flat()
	# Off the centre line: "away from the arena centre" (the fallback) is 45 deg off the car's way.
	var car: ChassisPhysics = _car("prototype", 0, Vector3(8.0, 1.2, 0.0), 0.0)
	_make_rig([car], [{"id": 0, "kind": "lamp_post", "pos": Vector3(8.0, 0.0, -8.0), "yaw_deg": 90.0}])
	await await_physics_frames(10)
	var lamp: KnockableLamp = _rig.props[0]
	car.queue_correction(CarState.from_transform(car.global_transform, Vector3(0.0, 0.0, -3.0), Vector3.ZERO), 1.0)
	await await_physics_frames(120)
	assert_false(lamp.destroyed, "slow car does not knock the lamp over")
	assert_true(car.global_position.z > -8.0, "slow car stopped by the pole (z %.2f)" % car.global_position.z)
	var fast: float = Tuning.get_float("weapons.lamp_break_speed_mps") + 8.0
	car.queue_correction(CarState.from_transform(Transform3D(Basis.IDENTITY, Vector3(8.0, 1.2, 4.0)),
			Vector3(0.0, 0.0, -fast), Vector3.ZERO), 1.0)
	var inp := PlayerInput.new()
	inp.throttle = 1.0
	for _i: int in 70:
		car.set_input(inp)
		await await_physics_frames(1)
	assert_true(lamp.destroyed and lamp.is_presented_destroyed(), "fast car knocked the lamp over")
	assert_true(car.global_position.z < -12.0, "fast car went past (z %.2f)" % car.global_position.z)
	assert_true(absf(angle_difference(lamp.fall_yaw, PI)) < 0.3, "falls the way the car went (-Z)")
	var ev: Array = _events.filter(func(e: Dictionary) -> bool: return e["kind"] == &"prop_destroyed")
	assert_eq(ev.size(), 1, "one prop_destroyed event")
	if ev.size() == 1:
		assert_true(SimEventSchema.validate(&"prop_destroyed", ev[0]["data"]).is_empty(), "event passes the schema")
	await await_process_frames(80)
	assert_near(lamp.fall_progress(), 1.0, 0.001, "lying on the ground")
	_rig.reset_round()
	await await_physics_frames(3)
	assert_false(lamp.destroyed or lamp.is_presented_destroyed(), "lamp stands again after reset")


func test_knocking_a_lamp_slows_the_car_and_swings_it_toward_the_pole() -> void:
	_flat()
	var car: ChassisPhysics = _car("prototype", 0, Vector3(0.0, 1.2, 0.0), 0.0)
	await await_physics_frames(10)
	car.linear_velocity = Vector3(0.0, 0.0, -14.0)
	car.angular_velocity = Vector3.ZERO
	var pole_right_front: Vector3 = car.global_position + Vector3(0.6, -1.0, -1.8)
	KnockableLamp.hit_car(car, pole_right_front)
	var loss: float = minf(14.0 * Tuning.get_float("weapons.lamp_hit_speed_loss"),
			Tuning.get_float("weapons.lamp_hit_max_loss_mps"))
	assert_near(car.linear_velocity.length(), 14.0 - loss, 0.01, "speed lost to the pole")
	assert_true(loss > 2.0, "a hit you can feel (%.2f m/s)" % loss)
	await await_physics_frames(1)
	assert_true(car.angular_velocity.y < -0.05, "nose swings right, toward the pole (%.3f)" % car.angular_velocity.y)


func test_fall_off_respawn_ko_and_crusher_with_victim() -> void:
	ChassisFixture.build_ground(_world, 40.0)  # 40 m square, pit beyond x = 20
	var crusher: ChassisPhysics = _car("crusher", 0, Vector3(0.0, 1.4, 6.0), 0.0)
	var victim: ChassisPhysics = _car("prototype", 1, Vector3(0.0, 1.2, -0.5), 90.0)
	_make_rig([crusher, victim], [])
	var spawns: Array[Transform3D] = [Transform3D(Basis.IDENTITY, Vector3(0.0, 1.4, 14.0)),
			Transform3D(Basis.IDENTITY, Vector3(0.0, 1.2, -14.0))]
	_rig.set_spawn_points(spawns)
	var zone := FallOffZone.new()
	_world.add_child(zone)
	zone.position = Vector3(0.0, -15.0, 0.0)  # top at -10 < weapons.compactor_fall_y
	zone.setup([crusher, victim], _rig.hulls, spawns, Vector3(400.0, 10.0, 400.0))
	await await_physics_frames(30)
	# Plain fall: -35 HP, nearest spawn, invulnerable.
	victim.queue_correction(CarState.from_transform(Transform3D(Basis.IDENTITY, Vector3(40.0, 2.0, -10.0)),
			Vector3.ZERO, Vector3.ZERO), 1.0)
	var hp0: int = _rig.hulls[1].hp
	await _until(func() -> bool: return zone.respawns >= 1, 240)
	assert_eq(_rig.hulls[1].hp, hp0 - Tuning.get_int("weapons.rooftop_fall_damage"), "fall damage")
	assert_true(_rig.hulls[1].invulnerable, "respawn invulnerability")
	await await_physics_frames(3)
	assert_true(victim.global_position.distance_to(spawns[1].origin) < 1.5, "at the nearest spawn")
	# Falling at <= fall damage is a KO.
	_rig.hulls[0].set_hp(Tuning.get_int("weapons.rooftop_fall_damage"))
	crusher.queue_correction(CarState.from_transform(Transform3D(Basis.IDENTITY, Vector3(40.0, 2.0, 10.0)),
			Vector3.ZERO, Vector3.ZERO), 1.0)
	await _until(func() -> bool: return zone.respawns >= 2, 240)
	assert_false(_rig.hulls[0].is_alive(), "low-HP fall is a KO")
	# Crusher falling with a victim in its jaws.
	_rig.reset_round()
	_events.clear()
	for c: ChassisPhysics in [crusher, victim]:
		c.queue_correction(CarState.from_transform(Transform3D(Basis.IDENTITY, Vector3.ZERO), Vector3.ZERO, Vector3.ZERO), 1.0)
	crusher.queue_correction(CarState.from_transform(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.4, 6.0)), Vector3.ZERO, Vector3.ZERO), 1.0)
	victim.queue_correction(CarState.from_transform(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.0, 1.2, -0.5)), Vector3.ZERO, Vector3.ZERO), 1.0)
	await await_physics_frames(60)
	_rig.loadouts[0].add_charges(1)
	var press := PlayerInput.new()
	press.special_counter = 1
	_rig.step_slot(0, press, PlayerInput.new(), 1.0 / 60.0)
	assert_true(_rig.specials[0].is_busy(), "Crusher grabbed the victim")
	await await_physics_frames(30)
	var crusher_hp: int = _rig.hulls[0].hp
	crusher.queue_correction(CarState.from_transform(Transform3D(Basis.IDENTITY, Vector3(45.0, 3.0, 0.0)),
			Vector3.ZERO, Vector3.ZERO), 1.0)
	await _until(func() -> bool: return _events.any(func(ev: Dictionary) -> bool:
		return ev["kind"] == &"fall_off_respawn" and int(ev["data"]["player_slot"]) == 0), 300)
	var victim_falls: int = _events.filter(func(ev: Dictionary) -> bool:
		return ev["kind"] == &"fall_off_respawn" and int(ev["data"]["player_slot"]) == 1).size()
	assert_eq(victim_falls, 0, "victim released before the zone: no fall-off penalty")
	assert_false(_rig.specials[0].is_busy(), "victim released")
	assert_eq(_rig.hulls[0].hp, crusher_hp - Tuning.get_int("weapons.rooftop_fall_damage"), "Crusher took the fall penalty")


func _until(cond: Callable, frames: int) -> void:
	for _i: int in frames:
		if cond.call():
			return
		await await_physics_frames(1)


func _flat() -> void:
	ChassisFixture.build_ground(_world, 200.0)


func _car(id: String, slot: int, at: Vector3, yaw: float) -> ChassisPhysics:
	var car: ChassisPhysics = VehicleRegistry.instantiate(id, slot)
	car.position = at
	car.rotation_degrees = Vector3(0.0, yaw, 0.0)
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
