## T-010 loopback 2P weapons & pickups test (ADR 0015 DoD):
## Host collects a `?` crate pad, drops a Proximity Mine, and damages Guest car over the
## `LoopbackHarness` (80 ms RTT, 20 ms jitter, 5 % drop). Asserts on the Guest's actual scene
## nodes: collected pad icon is hidden, `Mine_<id>` exists in Guest `ProjectileView` at the right
## position, and Guest's HUD HP bar matches Host's HP.
extends TestCase

const HUD_SCENE: String = "res://ui/hud/battle_hud.tscn"

var _harness: LoopbackHarness = null
var _host_rig: CombatRig = null
var _guest_rig: CombatRig = null
var _guest_hud: Node = null
var _guest_events: Array[StringName] = []


func before_each() -> void:
	tick_budget = 1200
	_guest_events.clear()


func after_each() -> void:
	if _guest_hud != null and is_instance_valid(_guest_hud):
		_guest_hud.queue_free()
		_guest_hud = null
	if _host_rig != null and is_instance_valid(_host_rig):
		_host_rig.teardown()
		_host_rig.queue_free()
		_host_rig = null
	if _guest_rig != null and is_instance_valid(_guest_rig):
		_guest_rig.teardown()
		_guest_rig.queue_free()
		_guest_rig = null
	if _harness != null:
		_harness.teardown()
		_harness.queue_free()
		_harness = null


func test_guest_sees_pad_hidden_mine_node_and_hud_hp() -> void:
	_harness = LoopbackHarness.new()
	add_child(_harness)
	_harness.setup(Vector3(-12.0, 1.0, 0.0), 0.0, Vector3(12.0, 1.0, 0.0), 0.0, 40, 10, 0.05, 31)
	_harness.guest_authority.sim_event.connect(
			func(kind: StringName, _data: Dictionary) -> void: _guest_events.append(kind))

	var pads: Array[Dictionary] = [
		{"kind": "crate", "pos": Vector3(-30.0, 0.0, 0.0)},
		{"kind": "repair", "pos": Vector3(30.0, 0.0, 0.0)},
	]
	_host_rig = CombatRig.new()
	_harness.host_world.add_child(_host_rig)
	_host_rig.setup(
			[_harness.host_car_h, _harness.guest_car_h],
			[BoostMeter.new(Tuning.config), BoostMeter.new(Tuning.config)],
			pads, 99, _harness.host_authority)

	_guest_rig = CombatRig.new()
	_harness.guest_world.add_child(_guest_rig)
	_guest_rig.setup(
			[_harness.host_car_g, _harness.guest_car_g],
			[BoostMeter.new(Tuning.config), BoostMeter.new(Tuning.config)],
			pads, 99, _harness.guest_authority)

	_guest_hud = (load(HUD_SCENE) as PackedScene).instantiate() as BattleHud
	add_child(_guest_hud)
	_guest_hud.call("bind_combat", _guest_rig, 1, _harness.guest_authority)

	await await_physics_frames(20)

	# 1. Host collects pad 0 (? Crate) and also equips MINE -> 2-slot inventory replicated to Guest
	assert_true(_host_rig.pickups.consume_pickup(0, 0), "Host collects ? Crate pad 0")
	assert_false(_host_rig.pickups.pads[0].available)

	# 2. Host drops a Proximity Mine via WeaponLoadout at a known position
	_host_rig.loadouts[0].equip_standard(WeaponRegistry.MINE)
	var fire_inp := PlayerInput.new()
	fire_inp.fire_held = true
	_host_rig.step_slot(0, fire_inp, null, 1.0 / 60.0)
	assert_eq(_host_rig.pool.active_count(0), 1, "Host spawned 1 mine")
	var host_mine: Dictionary = _host_rig.pool.active_entries()[0]
	var mine_id: int = int(host_mine["id"])
	var mine_pos: Vector3 = host_mine["position"] as Vector3

	# 3. Host damages Guest car (slot 1) by 35 HP
	_host_rig.hulls[1].apply_damage(35, "wpn:autocannon", _harness.guest_car_h.global_position)
	var expected_guest_hp: int = _host_rig.hulls[1].hp

	# Step loopback transport so snapshots + reliable combat events arrive on Guest. Stay below
	# the 0.6 s arm delay: the mine sits 2.2 m behind the idle Host car and would detonate on it.
	await await_physics_frames(30)
	assert_eq(_host_rig.pool.active_count(0), 1, "Host mine still live (not armed yet)")

	# Assert on Guest's actual scene nodes
	var guest_pad0: PickupPad = _guest_rig.pickups.pads[0]
	assert_false(guest_pad0.available, "Guest pad 0 marked unavailable from snapshot bitmask")
	assert_false(guest_pad0.icon.visible, "Guest pad 0 icon mesh hidden")
	assert_true(_guest_rig.pickups.pads[1].icon.visible, "Guest pad 1 remains visible")

	var guest_mine_node: Node3D = _guest_rig.view.visual_node(mine_id)
	assert_true(guest_mine_node != null, "Guest ProjectileView spawned Mine_%d" % mine_id)
	if guest_mine_node != null:
		var dist: float = guest_mine_node.global_position.distance_to(mine_pos)
		assert_true(dist < 0.25, "Guest mine position matches Host (err=%.3fm)" % dist)

	assert_eq(_guest_rig.loadouts[0].inventory, _host_rig.loadouts[0].inventory,
			"Guest replicated Host multi-weapon inventory")
	assert_eq(_guest_rig.hulls[1].hp, expected_guest_hp, "Guest DamageHull HP matches Host")
	var guest_p1_bar: ProgressBar = (_guest_hud as BattleHud).top_bar.get_node("P1/BarWrap/Hp") as ProgressBar
	assert_eq(roundi(guest_p1_bar.value), expected_guest_hp, "Guest HUD HP bar matches Host HP")
	assert_true(_guest_events.has(&"pickup_collected"), "Guest received pickup_collected event")
	assert_true(_guest_events.has(&"weapon_fired"), "Guest received weapon_fired event")
	assert_true(_guest_events.has(&"hit_confirmed"), "Guest received hit_confirmed event")
