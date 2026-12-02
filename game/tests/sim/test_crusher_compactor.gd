## T-013: `VehicleRegistry`, Golden Special Crate and the Crusher's Hydraulic Compactor (game-design
## §5.1): capture, whiff (charge kept), crush damage, immunity, ejection into a blocked spot, every
## fail-safe, the simple fallback, and zero stuck state (never left frozen or collision-exempt).
extends TestCase

var _world: Node3D = null
var _crusher: ChassisPhysics = null
var _victim: ChassisPhysics = null
var _rig: CombatRig = null
var _phases: PackedStringArray = PackedStringArray()
var _restore: Dictionary = {}
var _counter: int = 0


func before_each() -> void:
	tick_budget = 900
	Authority.reset()
	_phases.clear()
	Authority.sim_event.connect(_on_event)
	_world = Node3D.new()
	add_child(_world)
	ChassisFixture.build_ground(_world, 200.0)
	_crusher = VehicleRegistry.instantiate(VehicleRegistry.CRUSHER, 0)
	_crusher.position = Vector3(0.0, 1.4, 0.0)
	_world.add_child(_crusher)
	_victim = VehicleRegistry.instantiate(VehicleRegistry.PROTOTYPE, 1)
	_victim.position = Vector3(0.0, 1.2, -6.0)
	_victim.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	_world.add_child(_victim)
	_rig = CombatRig.new()
	_world.add_child(_rig)
	_rig.setup([_crusher, _victim], [BoostMeter.new(Tuning.config), BoostMeter.new(Tuning.config)])
	_tune("slowmo.impact_scale", 1.0)  # keep sim time == frames here (slow-mo has its own tests)
	_tune("slowmo.ko_scale", 1.0)
	await await_physics_frames(20)


func after_each() -> void:
	Authority.sim_event.disconnect(_on_event)
	for key: String in _restore:
		Tuning.set_value(key, _restore[key])
	_restore.clear()
	_rig.teardown()
	_world.queue_free()
	Authority.reset()


func test_registry_loadout_and_special() -> void:
	assert_true(VehicleRegistry.has("crusher") and VehicleRegistry.ref_id("crusher") == "veh:crusher")
	assert_eq(VehicleRegistry.special_id("crusher"), CompactorSpecial.REF_ID)
	assert_eq(_rig.hulls[0].max_hp, 165, "Crusher HP from vehicles.crusher.max_hp")
	assert_eq(_rig.loadouts[0].special_max_charges, 1)
	assert_true(_rig.specials[0] is CompactorSpecial and _rig.specials[1] is StarCannonSpecial)
	for mount: String in ["HoodMount", "RoofMount", "TrunkMount", "LeftMount", "RightMount", "CompactorBay"]:
		assert_true(_crusher.has_node(mount), "Crusher has %s" % mount)


func test_capture_crush_and_eject() -> void:
	_activate()
	var sp: CompactorSpecial = _rig.specials[0]
	assert_true(sp.is_busy(), "captured")
	assert_eq(_rig.loadouts[0].special_charges, 0, "charge spent on a grab")
	assert_eq(_victim.control_mode, ChassisPhysics.ControlMode.PUPPET, "victim kinematic")
	assert_true(_crusher.get_collision_exceptions().has(_victim) and _victim.get_collision_exceptions().has(_crusher),
			"two-way collision exception")
	assert_near(_crusher.drive_scale, Tuning.get_float("weapons.compactor_drive_scale"), 1e-4)
	await await_physics_frames(_frames("weapons.compactor_grab_ms") + 2)
	assert_true(_victim.global_position.distance_to(sp.grab.bay_transform().origin) < 0.05, "on the bay")
	assert_eq(_rig.hulls[1].apply_damage(20, "autocannon"), 0, "immune to other damage while held")
	await await_physics_frames(_frames("weapons.compactor_crush_ms") + 2)
	assert_eq(_rig.hulls[1].hp, 100 - Tuning.get_int("weapons.compactor_damage"), "60 dmg crushed in")
	assert_eq(_phases.count("tick"), Tuning.get_int("weapons.compactor_ticks"), "4 ticks")
	assert_true(_phases.has("grab") and _phases.has("crush") and _phases.has("eject"))
	await await_physics_frames(3)
	assert_true(_victim.linear_velocity.y > 1.0, "launched up (%.1f)" % _victim.linear_velocity.y)
	assert_true(_victim.linear_velocity.z > 1.0, "launched backward (%.1f)" % _victim.linear_velocity.z)
	assert_true(_rig.hulls[1].invulnerable, "invulnerable after eject")
	assert_true(_crusher.get_collision_exceptions().has(_victim), "exception kept right after eject")
	await await_physics_frames(_frames("weapons.compactor_exception_ms") + 2)
	_assert_clean("after eject")


func test_whiff_keeps_the_charge_and_cools_down() -> void:
	_victim.queue_correction(CarState.from_transform(Transform3D(Basis(), Vector3(0.0, 1.2, 9.0)),
			Vector3.ZERO, Vector3.ZERO), 1.0)
	await await_physics_frames(3)
	_activate()
	var sp: CompactorSpecial = _rig.specials[0]
	assert_false(sp.is_busy(), "target behind the truck: no capture")
	assert_eq(_rig.loadouts[0].special_charges, 1, "charge kept on a whiff")
	assert_eq(_phases.count("whiff"), 1)
	assert_true(sp.whiff_left_s() > 0.0, "whiff cooldown")
	_press()
	assert_eq(_phases.count("whiff"), 1, "no second attempt during the cooldown")


func test_eject_into_blocked_spot_uses_a_free_fallback() -> void:
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6.0, 6.0, 4.0)
	cs.shape = box
	wall.add_child(cs)
	wall.position = Vector3(0.0, 3.0, 5.5)  # right where "behind-above" would be
	_world.add_child(wall)
	_activate()
	_tune("weapons.compactor_crush_ms", 200)
	await await_physics_frames(_frames("weapons.compactor_grab_ms") + 20)
	assert_false(_rig.specials[0].is_busy(), "ejected")
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = (_victim.get_node("BodyShape") as CollisionShape3D).shape
	q.transform = _victim.global_transform
	q.collision_mask = 1
	q.exclude = [_victim.get_rid()]
	assert_true(_world.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty(),
			"never unfrozen inside geometry")


func test_failsafes_release_cleanly() -> void:
	for path: String in ["crusher_ko", "timeout", "round_reset", "flip", "fall"]:
		await _reset_pair()
		if path == "timeout":
			_tune("weapons.compactor_timeout_ms", 500)
		if path == "fall":
			_tune("weapons.compactor_fall_y", 100.0)
		_activate()
		assert_true(_rig.specials[0].is_busy() or path == "fall", "%s: grabbed" % path)
		await await_physics_frames(8)
		match path:
			"crusher_ko":
				_rig.hulls[0].apply_damage(9999, "test")
			"round_reset":
				_rig.reset_round()
			"flip":
				_crusher.queue_correction(CarState.from_transform(Transform3D(
						Basis(Vector3.FORWARD, deg_to_rad(120.0)), _crusher.global_position + Vector3.UP),
						Vector3.ZERO, Vector3.ZERO), 1.0)
		await await_physics_frames(30 if path == "timeout" else 4)
		assert_false(_rig.specials[0].is_busy(), "%s: released" % path)
		if path == "fall":
			assert_eq(_rig.hulls[1].hp, 100, "fall: no damage to the victim")
		await await_physics_frames(_frames("weapons.compactor_exception_ms") + 2)
		_assert_clean(path)
		for key: String in ["weapons.compactor_timeout_ms", "weapons.compactor_fall_y"]:
			if _restore.has(key):
				Tuning.set_value(key, _restore[key])


func test_victim_ko_mid_crush_is_released_before_the_wreck() -> void:
	_rig.hulls[1].set_hp(20)
	_activate()
	await await_physics_frames(_frames("weapons.compactor_grab_ms") + _frames("weapons.compactor_crush_ms") / 2)
	assert_eq(_rig.hulls[1].hp, 0, "KO by the crush")
	assert_true(_phases.has("release"), "released at the bay")
	assert_true(_rig.damage_vfx[1].wreck.active, "Total Wreck")
	assert_true(_victim.control_mode != ChassisPhysics.ControlMode.PUPPET, "wreck not left frozen")
	assert_false(_crusher.get_collision_exceptions().has(_victim), "exception removed at once")
	assert_eq(_rig.hulls[1].exclusive_source, "")


func test_simple_fallback_freezes_victim_and_crusher() -> void:
	_tune("weapons.compactor_simple", true)
	_activate()
	await await_physics_frames(_frames("weapons.compactor_grab_ms") + 4)
	assert_true(_crusher.frozen_by_special, "no Crusher driving during the crush")
	var held: Vector3 = _victim.global_position
	await await_physics_frames(10)
	assert_true(_victim.global_position.distance_to(held) < 0.01, "victim frozen in place")
	await await_physics_frames(_frames("weapons.compactor_crush_ms") + 4)
	assert_false(_crusher.frozen_by_special)
	await await_physics_frames(_frames("weapons.compactor_exception_ms") + 2)
	_assert_clean("simple")


func test_golden_special_crate() -> void:
	_tune("match.special_first_spawn_s", 0.5)
	_tune("match.special_respawn_s", 1.0)
	var pad: PickupPad = _rig.pickups.add_pad(GoldenSpecialCrate.KIND, Vector3(40.0, 0.0, 0.0))
	_rig.pickups.reset_round()
	assert_false(pad.available, "not there at round start")
	await await_physics_frames(36)
	assert_true(pad.available, "first spawn after match.special_first_spawn_s")
	assert_true(_rig.pickups.consume_pickup(pad.pad_index, 0), "taken with an empty Slot 2")
	assert_eq(_rig.loadouts[0].special_charges, _rig.loadouts[0].special_max_charges, "refilled to max")
	await await_physics_frames(roundi(GoldenSpecialCrate.respawn_s() * 60.0) + 2)
	assert_false(_rig.pickups.consume_pickup(pad.pad_index, 0), "full Slot 2: crate stays")
	assert_true(pad.available)


# --- helpers ---

func _press() -> void:
	var prev := PlayerInput.new()
	prev.special_counter = _counter
	_counter += 1
	var inp := PlayerInput.new()
	inp.special_counter = _counter
	_rig.step_slot(0, inp, prev, 1.0 / 60.0)


func _activate() -> void:
	_rig.loadouts[0].add_charges(1)
	_press()


func _reset_pair() -> void:
	_rig.reset_round()
	_crusher.queue_correction(CarState.from_transform(Transform3D(Basis(), Vector3(0.0, 1.4, 0.0)),
			Vector3.ZERO, Vector3.ZERO), 1.0)
	_victim.queue_correction(CarState.from_transform(Transform3D(Basis(Vector3.UP, PI * 0.5),
			Vector3(0.0, 1.2, -6.0)), Vector3.ZERO, Vector3.ZERO), 1.0)
	await await_physics_frames(30)
	_rig.hulls[1].set_invulnerable(0.0)
	_rig.hulls[1].invulnerable = false


func _assert_clean(label: String) -> void:
	assert_true(_victim.control_mode != ChassisPhysics.ControlMode.PUPPET and not _victim.freeze,
			"%s: victim unfrozen" % label)
	assert_false(_crusher.get_collision_exceptions().has(_victim) or _victim.get_collision_exceptions().has(_crusher),
			"%s: no collision exception left" % label)
	assert_eq(_rig.hulls[1].exclusive_source, "", "%s: damage open again" % label)
	assert_near(_crusher.drive_scale, 1.0, 1e-4, "%s: Crusher full speed" % label)


func _frames(ms_key: String) -> int:
	return ceili(Tuning.get_int(ms_key) / (1000.0 / 60.0))


func _tune(key: String, value: Variant) -> void:
	if not _restore.has(key):
		_restore[key] = Tuning.get_value(key)
	Tuning.set_value(key, value)


func _on_event(kind: StringName, data: Dictionary) -> void:
	if kind == &"compactor_grab":
		_phases.append(str(data["phase"]))
