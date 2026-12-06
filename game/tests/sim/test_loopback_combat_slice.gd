## T-013b 2P combat vertical slice over `LoopbackHarness` (80 ms RTT, 20 ms jitter, 5 % drop), cars
## facing each other. Scripted duel (Host prototype vs Guest Crusher): pickup -> Auto-Cannon burst
## fired by the Guest through its net input -> Homing knockback on the Guest car -> Sky Mortar ->
## Rocket Salvo -> mine -> Compactor with the Guest as Crusher (Special pressed over the net) -> KO
## with the Takedown slow-mo; then the Guest as Compactor victim of a Host Crusher. Asserts on the Guest: HP / ammo / HUD equal the Host's, projectile nodes
## appear and disappear, pads hide, the victim stays on the shown bay, authority-follow re-converges
## < 300 ms after knockback and eject, `time_scale` mirrors and returns to 1.0, and every world
## event is presented no earlier than its Host `sim_tick` on the playhead.
extends TestCase

const HUD_SCENE: String = "res://ui/hud/battle_hud.tscn"
const PADS: Array[Dictionary] = [{"kind": "crate", "pos": Vector3(0.0, 0.0, 20.0)}]

var _h: LoopbackHarness = null
var _host_rig: CombatRig = null
var _guest_rig: CombatRig = null
var _hud: Node = null
var _host_ticks: Dictionary = {}  # kind -> Array[int] Host sim_ticks of world events not yet seen
var _early: Array[String] = []
var _world_events: int = 0
var _guest_special: int = 0


func before_each() -> void:
	tick_budget = 2400
	Tuning.set_value("slowmo.impact_scale", 1.0)
	_host_ticks.clear()
	_early.clear()
	_world_events = 0
	_guest_special = 0


func after_each() -> void:
	Tuning.set_value("slowmo.impact_scale", Tuning.config.default_value("slowmo.impact_scale"))
	SlowMoDirector.cancel(&"test")
	SlowMoDirector.bind_authority(Authority)
	if _hud != null and is_instance_valid(_hud):
		_hud.queue_free()
	_hud = null
	for rig: CombatRig in [_host_rig, _guest_rig]:
		if rig != null and is_instance_valid(rig):
			rig.teardown()
			rig.queue_free()
	_host_rig = null
	_guest_rig = null
	if _h != null:
		_h.teardown()
		_h.queue_free()
		_h = null
	Authority.reset()
	Engine.time_scale = 1.0


func test_scripted_duel_matches_on_the_guest() -> void:
	_setup(["prototype", "crusher"])
	await await_physics_frames(40)
	# 1. Pickup: the Host takes the crate, the Guest pad hides.
	assert_true(_host_rig.pickups.consume_pickup(0, 0), "Host collects the crate pad")
	await await_physics_frames(20)
	assert_false(_guest_rig.pickups.pads[0].icon.visible, "Guest pad icon hidden")
	# 2. Auto-Cannon burst fired by the Guest player through its net input.
	_host_rig.loadouts[1].equip_standard(WeaponRegistry.AUTOCANNON)
	var hp0: int = _host_rig.hulls[0].hp
	_guest_fire(true)
	await await_physics_frames(30)
	_guest_fire(false)
	assert_true(_host_rig.hulls[0].hp < hp0, "Guest's Auto-Cannon burst hit the Host car")
	await _assert_mirrored("auto-cannon")
	# 3. Homing hit with knockback on the Guest car, re-converged within 300 ms.
	hp0 = _host_rig.hulls[1].hp
	_host_fire(WeaponRegistry.HOMING_MISSILE)
	var hit: bool = false
	for _i: int in 90:
		await await_physics_frames(1)
		if _host_rig.hulls[1].hp < hp0:
			hit = true
			break
	assert_true(hit, "Homing Missile hit the Guest car")
	await await_physics_frames(18)
	assert_true(_h.guest_error_m() < 0.5, "re-converged 300 ms after knockback (%.2f m)" % _h.guest_error_m())
	await _assert_mirrored("homing")
	# 4. Sky Mortar and Rocket Salvo: the Guest shows each projectile node, then removes it.
	for weapon: int in [WeaponRegistry.SKY_MORTAR, WeaponRegistry.ROCKET_SALVO]:
		var ids: Array[int] = _host_fire(weapon)
		assert_false(ids.is_empty(), "Host fired weapon %d" % weapon)
		var seen: bool = false
		var gone: bool = false
		for _i: int in 200:
			await await_physics_frames(1)
			var shown: bool = ids.any(func(id: int) -> bool: return _guest_rig.view.visual_node(id) != null)
			seen = seen or shown
			if seen and not shown and _host_rig.pool.active_count(0) == 0:
				gone = true
				break
		assert_true(seen and gone, "Guest node for weapon %d appears and disappears" % weapon)
		await _assert_mirrored("weapon %d" % weapon)
		_host_rig.reset_round()
		await await_physics_frames(20)
	# 5. Mine: dropped behind the Host and shown on the Guest at the Host's position.
	var mine: Array[int] = _host_fire(WeaponRegistry.MINE)
	await await_physics_frames(24)
	var node: Node3D = _guest_rig.view.visual_node(mine[0]) if not mine.is_empty() else null
	assert_true(node != null, "Guest shows the mine")
	await _assert_mirrored("mine")
	# 6. Compactor, Guest as Crusher: the Special is pressed on the Guest device.
	_host_rig.reset_round()
	_reposition()
	await await_physics_frames(90)
	_host_rig.loadouts[1].add_charges(1)
	await await_physics_frames(20)
	_guest_press_special()
	var grabbed: bool = false
	for _i: int in 40:
		await await_physics_frames(1)
		if _host_rig.specials[1].is_busy():
			grabbed = true
			break
	assert_true(grabbed, "Host ran the Guest's Special press (Compactor grab)")
	await _assert_held_on_bay(_h.host_car_g, _guest_rig.specials[1], 0)
	await await_physics_frames(60)
	await _assert_mirrored("compactor crusher")
	# 7. KO with the Takedown slow-mo: the Guest mirrors the scale and returns to 1.0.
	Tuning.set_value("slowmo.impact_scale", Tuning.config.default_value("slowmo.impact_scale"))
	SlowMoDirector.cancel()
	SlowMoDirector.bind_authority(_h.host_authority)
	_host_rig.hulls[1].apply_damage(9999, "test")
	assert_true(SlowMoDirector.is_takedown_active(), "Host KO Takedown")
	var ko: float = Tuning.get_float("slowmo.ko_scale")
	var mirrored: bool = false
	for _i: int in 60:
		await await_process_frames(1)
		if absf(_h.guest_session.synced_time_scale - ko) < 0.011:
			mirrored = true
			break
	assert_true(mirrored, "Guest time_scale mirrors the Takedown")
	var back: bool = false
	for _i: int in roundi(Tuning.get_int("slowmo.ko_ms") / (1000.0 / 60.0)) + 60:
		await await_process_frames(1)
		if not SlowMoDirector.is_active() and is_equal_approx(_h.guest_session.synced_time_scale, 1.0):
			back = true
			break
	assert_true(back, "Guest time_scale back to 1.0 (%.2f)" % _h.guest_session.synced_time_scale)
	await _assert_mirrored("ko")
	assert_true(_world_events > 10, "world events presented on the playhead (%d)" % _world_events)
	assert_true(_early.is_empty(), "no world event before its sim_tick: %s" % ", ".join(_early))


func test_guest_as_compactor_victim_on_the_bay_and_reconverged() -> void:
	_setup(["crusher", "prototype"])
	await await_physics_frames(40)
	_reposition()
	await await_physics_frames(90)
	_host_rig.loadouts[0].add_charges(1)
	var press := PlayerInput.new()
	press.special_counter = 1
	_host_rig.step_slot(0, press, PlayerInput.new(), 1.0 / 60.0)
	assert_true(_host_rig.specials[0].is_busy(), "Host Crusher grabbed the Guest car")
	await _assert_held_on_bay(_h.guest_car_g, _guest_rig.specials[0], 1)
	await await_physics_frames(18)
	var dv: float = _h.guest_car_g.linear_velocity.distance_to(_h.guest_car_h.linear_velocity)
	assert_true(dv < 1.0, "Guest follows the eject 300 ms later (dv %.2f m/s)" % dv)
	await await_physics_frames(150)
	assert_true(_h.guest_error_m() < 0.3, "re-converged after the eject (%.2f m)" % _h.guest_error_m())
	await _assert_mirrored("compactor victim")
	assert_true(_early.is_empty(), "no world event before its sim_tick: %s" % ", ".join(_early))


func _setup(ids: Array[String]) -> void:
	_h = LoopbackHarness.new()
	_h.vehicle_ids = ids
	add_child(_h)
	_h.setup(Vector3(-4.0, 1.4, 0.0), -90.0, Vector3(4.0, 1.4, 0.0), 90.0, 40, 10, 0.05, 53)
	_host_rig = _make_rig(_h.host_world, [_h.host_car_h, _h.guest_car_h], _h.host_authority)
	_guest_rig = _make_rig(_h.guest_world, [_h.host_car_g, _h.guest_car_g], _h.guest_authority)
	_h.host_session.guest_input_applied.connect(
			func(inp: PlayerInput, prev: PlayerInput, dt: float) -> void: _host_rig.step_slot(1, inp, prev, dt))
	_hud = (load(HUD_SCENE) as PackedScene).instantiate() as BattleHud
	add_child(_hud)
	_hud.call("bind_combat", _guest_rig, 1, _h.guest_authority)
	_h.host_authority.envelope_emitted.connect(_on_host_envelope)
	_h.guest_authority.sim_event.connect(_on_guest_event)


func _make_rig(world: Node3D, cars: Array[ChassisPhysics], auth: Node) -> CombatRig:
	var rig := CombatRig.new()
	world.add_child(rig)
	rig.setup(cars, [BoostMeter.new(Tuning.config), BoostMeter.new(Tuning.config)], PADS, 5, auth)
	return rig


## World events (not about the Guest's own car) go through the playhead (GuestSession).
static func _is_world(kind: String, data: Dictionary) -> bool:
	if kind == "slow_mo_trigger":
		return false
	return not (int(data.get("player_slot", -1)) == 1 or int(data.get("target", -1)) == 1)


func _on_host_envelope(env: Dictionary) -> void:
	var kind: String = str(env["kind"])
	if _is_world(kind, env["data"] as Dictionary):
		var ticks: Array = _host_ticks.get(kind, [])
		ticks.append(int(env["sim_tick"]))
		_host_ticks[kind] = ticks


func _on_guest_event(kind: StringName, data: Dictionary) -> void:
	var k: String = str(kind)
	if not _is_world(k, data) or not _host_ticks.has(k) or (_host_ticks[k] as Array).is_empty():
		return
	var ticks: Array = _host_ticks[k]
	ticks.sort()
	var tick: int = int(ticks.pop_front())
	_world_events += 1
	var head: float = _h.guest_session.interpolator.playout_tick()
	if head < float(tick) - 1e-3:
		_early.append("%s@%.1f<%d" % [k, head, tick])


func _assert_mirrored(phase: String) -> void:
	var ok: bool = false
	for _i: int in 40:
		await await_physics_frames(1)
		ok = true
		for s: int in 2:
			ok = ok and _guest_rig.hulls[s].hp == _host_rig.hulls[s].hp \
					and _guest_rig.loadouts[s].standard_ammo == _host_rig.loadouts[s].standard_ammo \
					and _guest_rig.loadouts[s].standard_id == _host_rig.loadouts[s].standard_id
		if ok:
			break
	assert_true(ok, "%s: Guest HP / ammo match the Host (host %d/%d, guest %d/%d)" % [phase,
			_host_rig.hulls[0].hp, _host_rig.hulls[1].hp, _guest_rig.hulls[0].hp, _guest_rig.hulls[1].hp])
	var bar: ProgressBar = (_hud as BattleHud).top_bar.get_node("P1/BarWrap/Hp") as ProgressBar
	assert_eq(roundi(bar.value), _host_rig.hulls[1].hp, "%s: Guest HUD shows its own HP" % phase)


func _assert_held_on_bay(victim: ChassisPhysics, special: CompactorSpecial, victim_slot: int) -> void:
	var grab_frames: int = ceili(Tuning.get_int("weapons.compactor_grab_ms") / (1000.0 / 60.0)) + 1
	var held: int = 0
	var worst: float = 0.0
	for _i: int in 160:
		await await_physics_frames(1)
		if special.attached_slot() == victim_slot:
			held += 1
			if held > grab_frames:
				worst = maxf(worst, victim.global_position.distance_to(special.grab.bay_transform().origin))
		elif held > 0:
			break
	assert_true(held > 20, "Guest shows slot %d on the bay (%d frames)" % [victim_slot, held])
	assert_true(worst < 0.3, "victim stays on the shown bay (worst %.3f m)" % worst)


func _host_fire(weapon_id: int) -> Array[int]:
	var before: Array[int] = []
	for e: Dictionary in _host_rig.pool.active_entries():
		before.append(int(e["id"]))
	_host_rig.loadouts[0].equip_standard(weapon_id)
	var inp := PlayerInput.new()
	inp.fire_held = true
	_host_rig.step_slot(0, inp, null, 1.0 / 60.0)
	var ids: Array[int] = []
	for e: Dictionary in _host_rig.pool.active_entries():
		if not before.has(int(e["id"])):
			ids.append(int(e["id"]))
	return ids


func _guest_fire(held: bool) -> void:
	var inp := PlayerInput.new()
	inp.fire_held = held
	inp.special_counter = _guest_special
	_h.guest_session.set_local_input(inp)


func _guest_press_special() -> void:
	_guest_special += 1
	_guest_fire(false)


## Puts the Guest Crusher 6.5 m in front of the Host car, facing it (Host-side teleport, Guest follows).
func _reposition() -> void:
	var host: ChassisPhysics = _h.host_car_h
	var guest: ChassisPhysics = _h.guest_car_h
	guest.linear_velocity = Vector3.ZERO
	guest.angular_velocity = Vector3.ZERO
	var fwd: Vector3 = -host.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var pos: Vector3 = host.global_position + fwd * 6.5 + Vector3(0.0, 0.2, 0.0)
	guest.global_transform = Transform3D.IDENTITY.looking_at(-fwd, Vector3.UP).translated(pos)
	_h.host_session.apply_external_impulse(1, Vector3.ZERO)
