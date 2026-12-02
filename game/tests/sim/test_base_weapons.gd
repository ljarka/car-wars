## T-010 base combat tests: `DamageHull`, `WeaponLoadout`, `PickupManager`, `AutoCannonWeapon`,
## the Machine Gun (+ gatling `PodSpinner`),
## and `ProximityMineWeapon` (arm delay, trigger radius, max-3 cap, Repair Kit full-HP guard).
extends TestCase

var _world: Node3D = null
var _cars: Array[ChassisPhysics] = []
var _meters: Array[BoostMeter] = []
var _rig: CombatRig = null
var _events: Array[Dictionary] = []


func before_each() -> void:
	tick_budget = 900
	Authority.reset()
	_events.clear()
	if not Authority.sim_event.is_connected(_on_event):
		Authority.sim_event.connect(_on_event)
	_world = Node3D.new()
	add_child(_world)
	ChassisFixture.build_ground(_world, 200.0)
	_cars = [
		ChassisFixture.spawn_car(_world, Vector3(0.0, 1.0, 12.0), 0.0),
		ChassisFixture.spawn_car(_world, Vector3(0.0, 1.0, -8.0), 180.0),
	]
	for car: ChassisPhysics in _cars:
		ChassisFixture.add_weapon_mounts(car)
	_meters = [BoostMeter.new(Tuning.config), BoostMeter.new(Tuning.config)]
	_rig = CombatRig.new()
	_world.add_child(_rig)
	_rig.setup(_cars, _meters, [
		{"kind": "crate", "pos": Vector3(-30.0, 0.0, 0.0)},
		{"kind": "repair", "pos": Vector3(30.0, 0.0, 0.0)},
		{"kind": "boost", "pos": Vector3(0.0, 0.0, 40.0)},
	], 42)


func after_each() -> void:
	if Authority.sim_event.is_connected(_on_event):
		Authority.sim_event.disconnect(_on_event)
	if _world != null:
		_world.queue_free()
		_world = null
	_cars.clear()
	_meters.clear()
	_rig = null
	Authority.reset()


func _on_event(kind: StringName, data: Dictionary) -> void:
	_events.append({"kind": kind, "data": data})


func _count_events(kind: StringName) -> int:
	var n: int = 0
	for e: Dictionary in _events:
		if e["kind"] == kind:
			n += 1
	return n


func test_damage_hull_invuln_heal_and_ram() -> void:
	var hull: DamageHull = _rig.hulls[0]
	var max_hp: int = Tuning.get_int("vehicles.prototype.max_hp")
	assert_eq(hull.hp, max_hp, "starts at vehicle max_hp")
	hull.set_invulnerable(0.25)
	assert_eq(hull.apply_damage(20, "wpn:mine"), 0, "invulnerable blocks damage")
	await await_physics_frames(20)  # > 0.25 s on SimClock
	assert_false(hull.invulnerable, "invulnerability expires on SimClock")
	assert_eq(hull.apply_damage(25, "wpn:mine"), 25, "takes damage once vulnerable")
	assert_eq(hull.hp, max_hp - 25)
	assert_eq(_count_events(&"hit_confirmed"), 1, "emits hit_confirmed")
	assert_eq(hull.heal(40), 25, "heal caps at max_hp")
	assert_eq(hull.hp, max_hp)
	_cars[0].ram_detected.emit(_cars[1], 12.0, 14.0)
	assert_eq(hull.hp, max_hp - 14, "consumes ram_detected")


func test_loadout_dual_slots_and_pods() -> void:
	var lo: WeaponLoadout = _rig.loadouts[0]
	assert_eq(lo.standard_id, WeaponRegistry.DEFAULT_WEAPON, "round starts with infinite default MG")
	assert_true(lo.is_infinite_active(), "default MG has infinite ammo")
	assert_eq(lo.inventory.size(), 0, "starts with 0 secondary weapons")
	assert_false(lo.consume_special(1), "0 charges denies special")
	assert_eq(_count_events(&"special_denied"), 1)
	lo.add_charges(3)
	assert_eq(lo.special_charges, lo.special_max_charges, "charges capped at max")

	# Collect 3 different secondary weapons
	var ac_ammo: int = Tuning.get_int("weapons.autocannon_ammo")
	var mine_ammo: int = Tuning.get_int("weapons.mine_ammo")
	var mortar_ammo: int = Tuning.get_int("weapons.sky_mortar_ammo")
	var homing_ammo: int = Tuning.get_int("weapons.homing_ammo")
	lo.equip_standard(WeaponRegistry.AUTOCANNON)
	assert_eq(lo.standard_id, WeaponRegistry.AUTOCANNON)
	assert_eq(lo.standard_ammo, ac_ammo)
	assert_true(lo.mg_pod_node() != null, "built-in Machine Gun pod stays permanently mounted")
	assert_true(lo.pod_node() != null, "attaches Auto-Cannon pod on LeftMount")
	assert_true(lo.pod_node().get_node_or_null("Spinner") is PodSpinner, "gatling pod spins")

	# Same weapon stacks ammo up to stack_cap
	lo.equip_standard(WeaponRegistry.AUTOCANNON)
	assert_eq(lo.standard_ammo, ac_ammo * 2, "same weapon stacks ammo")
	assert_eq(lo.inventory.size(), 1, "still 1 secondary slot")

	# Collect 2nd and 3rd secondary weapons
	lo.equip_standard(WeaponRegistry.MINE)
	lo.equip_standard(WeaponRegistry.SKY_MORTAR)
	assert_eq(lo.inventory.size(), 3, "holds 3 different secondary weapons")
	assert_eq(lo.standard_id, WeaponRegistry.SKY_MORTAR)
	assert_eq(lo.standard_ammo, mortar_ammo)

	# Cycle through inventory + default MG
	lo.cycle_inventory(1)
	assert_eq(lo.standard_id, WeaponRegistry.DEFAULT_WEAPON, "cycles to infinite MG")
	lo.cycle_inventory(1)
	assert_eq(lo.standard_id, WeaponRegistry.AUTOCANNON, "cycles to slot 0")
	lo.cycle_inventory(1)
	assert_eq(lo.standard_id, WeaponRegistry.MINE, "cycles to slot 1")
	assert_eq(lo.standard_ammo, mine_ammo)

	# 4th new weapon replaces the currently selected weapon (MINE at slot 1)
	lo.equip_standard(WeaponRegistry.HOMING_MISSILE)
	assert_eq(lo.inventory.size(), 3, "capped at 3 secondary weapons")
	assert_eq(lo.standard_id, WeaponRegistry.HOMING_MISSILE, "4th replaces selected slot")
	assert_eq(lo.standard_ammo, homing_ammo)
	assert_eq(int(lo.inventory[0]["id"]), WeaponRegistry.AUTOCANNON, "slot 0 untouched")
	assert_eq(int(lo.inventory[1]["id"]), WeaponRegistry.HOMING_MISSILE, "slot 1 replaced")
	assert_eq(int(lo.inventory[2]["id"]), WeaponRegistry.SKY_MORTAR, "slot 2 untouched")
	assert_eq(lo.special_charges, lo.special_max_charges, "Slot 2 independent of Slot 1")

	# Depleting a secondary weapon removes it and auto-switches to the next one
	lo.standard_ammo = 1
	lo.inventory[1]["ammo"] = 1
	var ctx: Dictionary = {
		"slot": 0, "car": _cars[0], "target_car": _cars[1], "target_hull": _rig.hulls[1],
		"target_slot": 1, "pool": _rig.pool, "authority": Authority,
	}
	assert_true(lo.step_fire(true, 1.0 / 60.0, ctx), "fires last homing missile")
	assert_eq(lo.inventory.size(), 2, "empty weapon removed from inventory")
	assert_eq(lo.standard_id, WeaponRegistry.SKY_MORTAR, "auto-switches to next weapon")


func test_pickups_crate_repair_guard_and_boost() -> void:
	var pm: PickupManager = _rig.pickups
	assert_false(pm.consume_pickup(1, 0), "Repair Kit is NOT consumed at full HP")
	assert_true(pm.pads[1].available, "Repair pad remains available")
	var heal_amt: int = Tuning.get_int("match.repair_heal_hp")
	_rig.hulls[0].apply_damage(heal_amt + 15, "test")
	assert_true(pm.consume_pickup(1, 0), "Repair Kit heals damaged car")
	assert_false(pm.pads[1].available, "Repair pad goes on respawn")
	assert_eq(_rig.hulls[0].hp, _rig.hulls[0].max_hp - 15, "heals repair_heal_hp")
	assert_true(pm.consume_pickup(0, 0), "? Crate equips a registered Standard Weapon")
	assert_true(_rig.loadouts[0].standard_id != WeaponRegistry.NONE)
	assert_false(pm.pads[0].available, "? Crate pad goes on respawn")
	_meters[0].value = 20.0
	assert_true(pm.consume_pickup(2, 0), "Boost Pad grants boost meter")
	assert_true(_meters[0].value > 20.0, "boost meter increased")
	assert_false(pm.consume_pickup(2, 0), "Boost Pad respects per-car cooldown")


func test_autocannon_hitscan_and_aggregation() -> void:
	await await_physics_frames(15)
	_rig.loadouts[0].equip_standard(WeaponRegistry.AUTOCANNON)
	var start_hp: int = _rig.hulls[1].hp
	var inp := PlayerInput.new()
	inp.fire_held = true
	for _i: int in 9:  # 150 ms at a 0.12 s cooldown -> exactly 2 shots
		_rig.step_slot(0, inp, null, 1.0 / 60.0)
		await await_physics_frames(1)
	assert_eq(_count_events(&"weapon_fired"), 2, "emitted 2 weapon_fired shots")
	assert_eq(_rig.hulls[1].hp, start_hp - 2 * Tuning.get_int("weapons.autocannon_damage"),
			"Auto-Cannon hitscan hit the target car twice")
	await await_physics_frames(20)  # flush aggregation windows
	_events.clear()
	# Hits landing inside one `autocannon_agg_ms` window collapse into a single summed event.
	var hull: DamageHull = _rig.hulls[1]
	var hp_before: int = hull.hp
	hull.queue_aggregated_damage(3, "wpn:autocannon", Vector3.ZERO)
	await await_physics_frames(2)
	hull.queue_aggregated_damage(3, "wpn:autocannon", Vector3.ZERO)
	assert_eq(hull.hp, hp_before - 6, "aggregated hits still apply HP immediately")
	assert_eq(_count_events(&"hit_confirmed"), 0, "no event before the window closes")
	await await_physics_frames(10)
	assert_eq(_count_events(&"hit_confirmed"), 1, "2 hits in 100 ms -> 1 hit_confirmed")
	var ev: Dictionary = _events[0]["data"] as Dictionary
	assert_eq(int(ev["dmg"]), 6, "aggregated hit_confirmed sums dmg")


func test_machine_gun_hitscan_and_spinner() -> void:
	await await_physics_frames(15)
	_rig.loadouts[0].equip_standard(WeaponRegistry.MACHINE_GUN)
	assert_true(_rig.loadouts[0].is_infinite_active(), "MG is infinite")
	assert_eq(_rig.loadouts[0].pod_node().get_parent().name, &"RightMount", "MG on RightMount")
	var start_hp: int = _rig.hulls[1].hp
	var inp := PlayerInput.new()
	inp.fire_held = true
	var ticks: int = int(ceil(Tuning.get_float("weapons.machine_gun_cooldown_s") * 60.0)) + 2
	for _i: int in ticks:  # 1 cooldown + 1 tick -> exactly 2 shots
		_rig.step_slot(0, inp, null, 1.0 / 60.0)
		await await_physics_frames(1)
	assert_eq(_count_events(&"weapon_fired"), 2, "emitted 2 Machine Gun shots")
	assert_eq(_rig.hulls[1].hp, start_hp - 2 * Tuning.get_int("weapons.machine_gun_damage"),
			"Machine Gun hitscan hit the target car twice")
	# The gatling barrel cluster spins up on its own weapon_fired events only.
	_rig.loadouts[0].equip_standard(WeaponRegistry.AUTOCANNON)
	var spinner: PodSpinner = _rig.loadouts[0].pod_node().get_node("Spinner") as PodSpinner
	assert_eq(spinner.spin_rps, 0.0, "idle gatling does not spin")
	_rig.step_slot(0, inp, null, 1.0 / 60.0)
	assert_true(spinner.spin_rps > 0.0, "gatling spins after a shot")


func test_mine_arm_trigger_and_cap() -> void:
	await await_physics_frames(15)
	var cap: int = Tuning.get_int("weapons.mine_max_active")
	for i: int in cap + 1:
		_rig.pool.spawn_mine(0, Vector3(-20.0 - float(i) * 5.0, 0.14, 0.0))
	assert_eq(_rig.pool.active_count(0), cap, "max active mines per player enforced (oldest evicted)")
	_rig.pool.reset_round()
	var target_pos: Vector3 = _cars[1].global_position
	_rig.pool.spawn_mine(0, target_pos + Vector3(0.0, 0.0, 1.0))
	var start_hp: int = _rig.hulls[1].hp
	await await_physics_frames(10)  # < 0.6 s arm delay
	assert_eq(_rig.hulls[1].hp, start_hp, "mine does not detonate before 0.6 s arm delay")
	await await_physics_frames(40)  # > 0.6 s arm delay -> triggers within 3.8 m
	assert_eq(_rig.hulls[1].hp, start_hp - Tuning.get_int("weapons.mine_damage"),
			"armed mine detonates and deals 30 dmg")
	assert_eq(_rig.pool.active_count(0), 0, "detonated mine removed from pool")
