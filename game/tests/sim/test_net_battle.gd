## T-059: the real networked `BattleScene` on the Host phone (`NetBattle`) with a raw Guest on the
## other end of a loopback. The Guest's gun and boost run at the tuned rate (they were stepped
## twice per tick: double fire rate, half the boost), nothing fires during the countdown, and in
## co-op two bots drive, fight and win against players who stand still.
extends TestCase

const MATCH_ID: String = "ab12"

var _nb: NetBattle = null
var _slot_node: Node = null
var _guest: MatchTransport = null
var _seq: int = 0
var _shots: Array[int] = [0, 0, 0, 0]
var _bot_hits: Array[String] = []


func before_each() -> void:
	tick_budget = 9000
	_shots = [0, 0, 0, 0]
	_seq = 0
	_bot_hits.clear()
	Authority.sim_event.connect(_on_event)


func after_each() -> void:
	Authority.sim_event.disconnect(_on_event)
	_nb.teardown()
	_nb.queue_free()
	_slot_node.queue_free()
	SlowMoDirector.cancel(&"test")
	Authority.reset()
	Tuning.reset_all()
	Tuning.save_now()
	Engine.time_scale = 1.0


func test_guest_gun_and_boost_run_at_the_tuned_rate() -> void:
	Tuning.set_value("match.countdown_s", 0.5)
	_launch([])
	while _nb.battle.match_controller.is_cars_frozen():
		await _guest_tick(true)
	assert_eq(_shots[1], 0, "no shots during the countdown")
	for _i: int in 120:
		await _guest_tick(true)
	var expected: float = 2.0 / Tuning.get_float("weapons.machine_gun_cooldown_s")
	assert_near(float(_shots[1]), expected, 2.0, "Guest shots in 2 s")
	for slot: int in 2:
		var meter: BoostMeter = _nb.battle.boost_meter(slot)
		meter.value = 100.0
		var solo := BoostMeter.new(Tuning.config)
		solo.value = meter.value
		assert_true(meter.try_activate() and solo.try_activate(), "boost on")
		var ticks: Array[int] = [0, 0]
		while solo.is_active():
			solo.tick(1.0 / 60.0, false)
			ticks[0] += 1
		while meter.is_active() and ticks[1] < 600:
			await _guest_tick(false)
			ticks[1] += 1
		assert_near(float(ticks[1]), float(ticks[0]), 3.0, "slot %d boost lasts as long as tuned" % slot)


func test_coop_bots_fight_and_win_against_idle_players() -> void:
	Tuning.set_value("match.countdown_s", 0.5)
	_launch(["bruiser", "interceptor"])
	var battle: BattleScene = _nb.battle
	assert_eq([battle.car_count(), battle.bots.size()], [4, 2], "4 cars, 2 bots")
	var hud: BattleHud = battle.hud as BattleHud
	assert_true(hud.coop != null and hud.coop.partner == 1, "co-op HUD with the partner")
	var start: Array[Vector3] = [battle.get_car(2).global_position, battle.get_car(3).global_position]
	var over: Array[int] = []
	battle.match_controller.round_ended.connect(func(w: int, _h: int, _g: int, _o: bool) -> void: over.append(w))
	for _i: int in 7200:
		await _guest_tick(false)
		if not over.is_empty():
			break
	assert_eq(over, [1] as Array[int], "the bots' team won the round")
	for i: int in 2:
		assert_true(battle.get_car(2 + i).global_position.distance_to(start[i]) > 5.0, "bot %d drove" % i)
		assert_true(_shots[2 + i] > 0, "bot %d fired" % i)
	assert_eq(_bot_hits.filter(func(src: String) -> bool: return src != "ram" and not src.begins_with("prop:")),
			[], "bots never shoot each other (the players did not fire)")


func test_wrecked_player_watches_the_partner_until_the_next_round() -> void:
	Tuning.set_value("match.countdown_s", 0.5)
	Tuning.set_value("match.round_over_s", 0.5)
	_launch(["bruiser", "interceptor"])
	var battle: BattleScene = _nb.battle
	for slot: int in [2, 3]:
		battle.set_car_driver(slot, null)  # quiet bots
	while battle.match_controller.is_cars_frozen():
		await _guest_tick(false)
	var hud: BattleHud = battle.hud as BattleHud
	assert_eq(hud.coop.ko_key(1), "HUD_PARTNER_KO", "partner banner")
	battle.combat.hulls[0].apply_damage(9999, "test")
	assert_eq(hud.coop.ko_key(0), "HUD_WATCHING_PARTNER", "own banner while the partner fights on")
	await _guest_tick(false)
	assert_eq(battle.camera.target, battle.get_car(0), "the wreck is shown first")
	for _i: int in 240:
		await _guest_tick(false)
	assert_eq(battle.camera.target, battle.get_car(1), "then the partner")
	assert_false(hud.coop.tag_visible(0), "no tag over a wreck")
	battle.combat.hulls[1].apply_damage(9999, "test")
	for _i: int in 900:
		await _guest_tick(false)
		if battle.combat.hulls[0].is_alive():
			break
	await _guest_tick(false)
	await await_process_frames(2)
	assert_eq(battle.camera.target, battle.get_car(0), "back in the own car next round")


func _launch(bots: Array) -> void:
	var pair: Array[MatchTransport] = LoopbackMatchTransport.create_pair(3)
	pair[0].configure(0, 0, 0.0)
	pair[1].configure(0, 0, 0.0)
	pair[0].connect_pair()
	_guest = pair[1]
	_nb = NetBattle.new()
	_slot_node = Node.new()
	add_child(_nb)
	add_child(_slot_node)
	var msg: Dictionary = {"arena": "desert_canyon", "host_car": "viper", "guest_car": "prototype",
			"seed": 5, "match_id": MATCH_ID}
	if not bots.is_empty():
		msg["bots"] = bots
	_nb.launch(_slot_node, pair[0], true, msg)
	_nb.battle.set_car_driver(0, null)


func _guest_tick(fire: bool) -> void:
	_seq += 1
	var inp := PlayerInput.new()
	inp.fire_held = fire
	var batch: Array[PlayerInput] = [inp]
	_guest.send_fast(NetCodecInput.encode(NetCodec.match_id_hash(MATCH_ID), _seq, batch))
	await await_physics_frames(1)


func _on_event(kind: StringName, data: Dictionary) -> void:
	if kind == &"weapon_fired":
		_shots[int(data["player_slot"])] += 1
	elif kind == &"hit_confirmed" and int(data["target"]) >= Teams.PLAYERS:
		_bot_hits.append(str(data["source"]))
