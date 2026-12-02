## T-014 roster & Specials: every `VehicleRegistry` car spawns with distinct P1 / P2 trims and its
## Special; Interceptor / Bruiser carry 2 charges; each Special's max damage stays within 35–70 % of
## the lightest car's HP (balance guard) and really lands on a target at point blank; Bass Quake hits
## a fake `destructible_props` member inside its radius only (contract) and is valid with none.
extends TestCase

const SPECIALS: Dictionary = {
	"prototype": "StarCannonSpecial", "crusher": "CompactorSpecial",
	"interceptor": "TwinPlasmaSpecial", "bruiser": "BassQuakeSpecial", "viper": "SwarmStormSpecial",
}


class FakeProp:
	extends Node3D
	var hits: int = 0

	func apply_prop_damage(_amount: int, _source: String) -> void:
		hits += 1


var _world: Node3D = null
var _rig: CombatRig = null
var _restore: Dictionary = {}


func before_each() -> void:
	tick_budget = 900
	Authority.reset()
	_world = Node3D.new()
	add_child(_world)
	ChassisFixture.build_ground(_world, 200.0)
	_tune("slowmo.impact_scale", 1.0)


func after_each() -> void:
	if _rig != null and is_instance_valid(_rig):
		_rig.teardown()
	_rig = null
	_world.queue_free()
	for key: String in _restore:
		Tuning.set_value(key, _restore[key])
	_restore.clear()
	SlowMoDirector.cancel(&"test")
	Authority.reset()


func test_every_car_spawns_with_trims_and_its_special() -> void:
	assert_eq(VehicleRegistry.ids().size(), SPECIALS.size(), "roster size")
	for id: String in VehicleRegistry.ids():
		var p1: ChassisPhysics = _spawn(id, 0, Vector3(-4.0, 1.4, 0.0), 0.0)
		var p2: ChassisPhysics = _spawn(id, 1, Vector3(4.0, 1.4, 0.0), 0.0)
		await await_physics_frames(2)
		var c1: Color = p1.get_node("Visual").get("_base_paint_color")
		var c2: Color = p2.get_node("Visual").get("_base_paint_color")
		var contrast: float = absf(c1.r - c2.r) + absf(c1.g - c2.g) + absf(c1.b - c2.b)
		assert_true(contrast > 0.1, "%s: P1 / P2 trims differ (%s / %s)" % [id, c1, c2])
		_rig = _make_rig([p1, p2])
		assert_eq(str(_rig.specials[0].get_script().get_global_name()), SPECIALS[id], "%s Special" % id)
		var want: int = 2 if id in ["interceptor", "bruiser"] else 1
		assert_eq(_rig.loadouts[0].special_max_charges, want, "%s charges" % id)
		_rig.teardown()
		_rig.queue_free()
		_rig = null
		p1.queue_free()
		p2.queue_free()
		await await_physics_frames(2)


func test_balance_guard_35_to_70_percent_of_lightest_hp() -> void:
	var lightest: int = 1 << 30
	for id: String in VehicleRegistry.ids():
		lightest = mini(lightest, Tuning.get_int("vehicles.%s.max_hp" % id))
	var max_dmg: Dictionary = {
		"spc:star_cannon": StarCannonSpecial.DAMAGE,
		"spc:compactor": Tuning.get_int("weapons.compactor_damage"),
		"spc:twin_plasma": 2 * Tuning.get_int("weapons.twin_plasma_damage"),
		"spc:bass_quake": Tuning.get_int("weapons.bass_quake_damage"),
		"spc:swarm_storm": SwarmStormSpecial.ROCKET_COUNT * Tuning.get_int("weapons.swarm_storm_damage"),
	}
	for spc: String in max_dmg:
		var share: float = float(max_dmg[spc]) / float(lightest)
		assert_true(share >= 0.35 and share <= 0.70,
				"%s max %d = %.0f %% of the lightest HP %d" % [spc, max_dmg[spc], share * 100.0, lightest])


func test_specials_land_within_their_max_at_point_blank() -> void:
	var cases: Dictionary = {
		"interceptor": 2 * Tuning.get_int("weapons.twin_plasma_damage"),
		"bruiser": Tuning.get_int("weapons.bass_quake_damage"),
		"viper": SwarmStormSpecial.ROCKET_COUNT * Tuning.get_int("weapons.swarm_storm_damage"),
	}
	for id: String in cases:
		var shooter: ChassisPhysics = _spawn(id, 0, Vector3(0.0, 1.4, 0.0), 0.0)
		var target: ChassisPhysics = _spawn(VehicleRegistry.CRUSHER, 1, Vector3(0.0, 1.4, -9.0), 90.0)
		_rig = _make_rig([shooter, target])
		await await_physics_frames(30)
		var hp0: int = _rig.hulls[1].hp
		var v0: Vector3 = target.linear_velocity
		_rig.loadouts[0].add_charges(2)
		var before: int = _rig.loadouts[0].special_charges
		_press(0)
		assert_eq(_rig.loadouts[0].special_charges, before - 1, "%s spent one charge" % id)
		var moved: bool = false
		for _i: int in 120:
			await await_physics_frames(1)
			moved = moved or target.linear_velocity.distance_to(v0) > 1.0
		var dealt: int = hp0 - _rig.hulls[1].hp
		assert_true(dealt > 0 and dealt <= cases[id], "%s dealt %d (max %d)" % [id, dealt, cases[id]])
		assert_true(moved, "%s pushed the target (external impulse)" % id)
		_rig.teardown()
		_rig.queue_free()
		_rig = null
		shooter.queue_free()
		target.queue_free()
		await await_physics_frames(2)


func test_bass_quake_props_contract() -> void:
	var bruiser: ChassisPhysics = _spawn(VehicleRegistry.BRUISER, 0, Vector3(0.0, 1.4, 0.0), 0.0)
	var other: ChassisPhysics = _spawn(VehicleRegistry.PROTOTYPE, 1, Vector3(60.0, 1.2, 0.0), 0.0)
	_rig = _make_rig([bruiser, other])
	await await_physics_frames(20)
	_rig.loadouts[0].add_charges(2)
	_press(0)  # no props in the group yet: still a valid activation
	assert_eq(_rig.loadouts[0].special_charges, 1, "activation without props")
	var near := FakeProp.new()
	var far := FakeProp.new()
	for p: FakeProp in [near, far]:
		p.add_to_group(&"destructible_props")
		_world.add_child(p)
	near.global_position = Vector3(5.0, 0.0, 0.0)
	far.global_position = Vector3(Tuning.get_float("weapons.bass_quake_radius_m") + 5.0, 0.0, 0.0)
	_press(0)
	assert_eq(near.hits, 1, "prop inside the radius damaged")
	assert_eq(far.hits, 0, "prop outside the radius untouched")


func _spawn(id: String, slot: int, at: Vector3, yaw: float) -> ChassisPhysics:
	var car: ChassisPhysics = VehicleRegistry.instantiate(id, slot)
	car.position = at
	car.rotation_degrees = Vector3(0.0, yaw, 0.0)
	_world.add_child(car)
	return car


func _make_rig(cars: Array[ChassisPhysics]) -> CombatRig:
	var rig := CombatRig.new()
	_world.add_child(rig)
	rig.setup(cars, [BoostMeter.new(Tuning.config), BoostMeter.new(Tuning.config)])
	return rig


func _press(slot: int) -> void:
	var prev := PlayerInput.new()
	prev.special_counter = 0
	var inp := PlayerInput.new()
	inp.special_counter = 1
	_rig.step_slot(slot, inp, prev, 1.0 / 60.0)


func _tune(key: String, value: Variant) -> void:
	if not _restore.has(key):
		_restore[key] = Tuning.get_value(key)
	Tuning.set_value(key, value)
