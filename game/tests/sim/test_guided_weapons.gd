## T-011 guided ordnance (specs/game-design.md §6.1): Sky Mortar lead + warning ring + blast,
## Homing Missile lock / tracking / knockback / evasion, Rocket Salvo hits. Solo authority.
extends TestCase

const DT: float = 1.0 / 60.0

var _world: Node3D = null
var _cars: Array[ChassisPhysics] = []
var _rig: CombatRig = null
var _events: Array[Dictionary] = []
var _restore: Dictionary = {}


func before_each() -> void:
	tick_budget = 900
	Authority.reset()
	_events.clear()
	_restore.clear()
	Authority.sim_event.connect(_on_event)
	_world = Node3D.new()
	add_child(_world)
	ChassisFixture.build_ground(_world, 300.0)
	_cars = [
		ChassisFixture.spawn_car(_world, Vector3(0.0, 1.0, 12.0), 0.0),
		ChassisFixture.spawn_car(_world, Vector3(0.0, 1.0, -8.0), 180.0),
	]
	for car: ChassisPhysics in _cars:
		ChassisFixture.add_weapon_mounts(car)
	_rig = CombatRig.new()
	_world.add_child(_rig)
	_rig.setup(_cars, [BoostMeter.new(Tuning.config), BoostMeter.new(Tuning.config)], [], 11)


func after_each() -> void:
	for key: String in _restore:
		Tuning.set_value(key, _restore[key])
	if Authority.sim_event.is_connected(_on_event):
		Authority.sim_event.disconnect(_on_event)
	if _world != null:
		_world.queue_free()
		_world = null
	_cars.clear()
	_rig = null
	Authority.reset()


func test_sky_mortar_ring_then_blast_on_the_target() -> void:
	_tune("weapons.sky_mortar_scatter_m", 0.0)
	await await_physics_frames(15)
	var hp0: int = _rig.hulls[1].hp
	var fired: Dictionary = _fire(WeaponRegistry.SKY_MORTAR)
	var land: Vector3 = fired["target_pos"] as Vector3
	var t1: Vector3 = _cars[1].global_position
	assert_true(Vector2(land.x - t1.x, land.z - t1.z).length() < 0.3, "aims at the (still) target")
	var ring: MortarWarningRing = _rig.fx.ring_node(int(fired["proj_id"]))
	assert_true(ring != null, "warning ring spawned from weapon_fired")
	assert_true(ring.global_position.distance_to(land) < 0.1, "ring on target_pos")
	var flight: float = Tuning.get_float("weapons.sky_mortar_flight_s")
	var warn: float = Tuning.get_float("weapons.sky_mortar_warning_s")
	await await_physics_frames(int((flight - warn) * 60.0) - 6)
	assert_false(ring.shown, "ring hidden until warning_s before impact")
	assert_eq(_rig.hulls[1].hp, hp0, "no damage while the shell flies")
	var shell: Vector3 = _rig.pool.active_entries()[0]["position"] as Vector3
	assert_true(shell.y > land.y + 5.0, "shell still high in the sky (%.1f m)" % shell.y)
	await await_physics_frames(12)
	assert_true(is_instance_valid(ring) and ring.shown, "ring pulsing before impact")
	await await_physics_frames(int(warn * 60.0) + 6)
	assert_eq(_rig.hulls[1].hp, hp0 - Tuning.get_int("weapons.sky_mortar_damage"), "blast damage")
	assert_eq(_count(&"projectile_exploded"), 1, "one detonation")
	assert_true(_rig.fx.explosions_presented >= 1, "explosion presented")
	assert_true(_cars[1].linear_velocity.y > 1.0, "upward blast")
	assert_eq(_rig.pool.active_count(), 0, "shell removed")


func test_sky_mortar_leads_a_moving_target() -> void:
	_tune("weapons.sky_mortar_scatter_m", 0.0)
	_cars[1].set_input(_throttle(1.0))
	await await_physics_frames(60)
	var pos: Vector3 = _cars[1].global_position
	var vel: Vector3 = _cars[1].linear_velocity
	assert_true(vel.length() > 5.0, "target is driving (%.1f m/s)" % vel.length())
	var land: Vector3 = _fire(WeaponRegistry.SKY_MORTAR)["target_pos"] as Vector3
	var want: Vector3 = MortarMath.predict(pos, vel, Tuning.get_float("weapons.sky_mortar_flight_s"))
	assert_true(Vector2(land.x - want.x, land.z - want.z).length() < 0.6,
			"lands on the predicted position, not the current one")


func test_sky_mortar_homes_onto_turning_target() -> void:
	_tune("weapons.sky_mortar_scatter_m", 0.0)
	_cars[1].set_input(_throttle(1.0))
	await await_physics_frames(45)
	var hp0: int = _rig.hulls[1].hp
	_fire(WeaponRegistry.SKY_MORTAR)
	# Target immediately brakes & reverses after launch; mortar must home onto the new path.
	_cars[1].set_input(_throttle(-1.0))
	await await_physics_frames(int(Tuning.get_float("weapons.sky_mortar_flight_s") * 60.0) + 12)
	assert_eq(_rig.hulls[1].hp, hp0 - Tuning.get_int("weapons.sky_mortar_damage"),
			"Sky Mortar homed onto braking/reversing target")


func test_homing_missile_locks_tracks_and_knocks_back() -> void:
	var st: CarState = _cars[1].capture_state()
	st.position = Vector3(8.0, 1.0, -8.0)  # ~22 deg off the shooter's nose
	_cars[1].queue_correction(st, 1.0)
	await await_physics_frames(15)
	var hp0: int = _rig.hulls[1].hp
	_fire(WeaponRegistry.HOMING_MISSILE)
	assert_true(_rig.pool.is_locked_on(1), "locked inside the +-45 deg cone")
	var snap := SnapshotState.new()
	Authority.collect_snapshot(snap)
	assert_true(snap.has_flag(1, SnapshotState.Flag.MISSILE_LOCKED_WARNING), "target warned")
	await await_physics_frames(60)
	assert_eq(_rig.hulls[1].hp, hp0 - Tuning.get_int("weapons.homing_damage"), "missile hit")
	assert_true(Vector2(_cars[1].linear_velocity.x, _cars[1].linear_velocity.z).length() > 2.0,
			"knockback")
	assert_false(_rig.pool.is_locked_on(1), "lock cleared after impact")


func test_homing_missile_evaded_by_leaving_the_seeker_cone() -> void:
	await await_physics_frames(15)
	var hp0: int = _rig.hulls[1].hp
	_fire(WeaponRegistry.HOMING_MISSILE)
	assert_true(_rig.pool.is_locked_on(1), "locked on the car ahead")
	await await_physics_frames(8)
	var st: CarState = _cars[1].capture_state()
	st.position = Vector3(0.0, 1.0, 30.0)  # Boost + hard turn: now behind the missile
	_cars[1].queue_correction(st, 1.0)
	await await_physics_frames(3)
	assert_false(_rig.pool.is_locked_on(1), "lock lost for good outside the cone")
	await await_physics_frames(150)
	assert_eq(_rig.hulls[1].hp, hp0, "evaded")


func test_rocket_salvo_three_rockets_hit() -> void:
	await await_physics_frames(15)
	var hp0: int = _rig.hulls[1].hp
	var fired: Dictionary = _fire(WeaponRegistry.ROCKET_SALVO)
	assert_eq(_rig.pool.active_count(0), Tuning.get_int("weapons.rocket_salvo_count"), "3 rockets")
	assert_eq(_rig.loadouts[0].standard_ammo, Tuning.get_int("weapons.rocket_salvo_ammo") - 1,
			"one salvo = one ammo")
	assert_true(int(fired["proj_id"]) > 0, "salvo carries its first projectile id")
	await await_physics_frames(60)
	assert_eq(_rig.hulls[1].hp, hp0 - 3 * Tuning.get_int("weapons.rocket_salvo_damage"),
			"all rockets micro-home into the target")
	assert_eq(_count(&"projectile_exploded"), 3, "three detonations")


## Equips `weapon_id` on slot 0, fires once, returns the `weapon_fired` data.
func _fire(weapon_id: int) -> Dictionary:
	_rig.loadouts[0].equip_standard(weapon_id)
	var inp := PlayerInput.new()
	inp.fire_held = true
	_rig.step_slot(0, inp, null, DT)
	for i: int in range(_events.size() - 1, -1, -1):
		if _events[i]["kind"] == &"weapon_fired":
			return _events[i]["data"] as Dictionary
	fail("no weapon_fired for weapon %d" % weapon_id)
	return {"target_pos": Vector3.ZERO, "proj_id": 0}


func _tune(key: String, value: Variant) -> void:
	if not _restore.has(key):
		_restore[key] = Tuning.get_value(key)
	Tuning.set_value(key, value)


func _throttle(v: float) -> PlayerInput:
	var inp := PlayerInput.new()
	inp.throttle = v
	return inp


func _on_event(kind: StringName, data: Dictionary) -> void:
	_events.append({"kind": kind, "data": data})


func _count(kind: StringName) -> int:
	var n: int = 0
	for e: Dictionary in _events:
		if e["kind"] == kind:
			n += 1
	return n
