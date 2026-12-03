## Sim tests for `MatchController` and `BattleScene` (T-017a):
## Best-of-3 scripted KO + timeout/Sudden Death rounds, Takedown slow-mo never cut short by
## `round_over`, car freeze during countdown, and Solo vs 2P pause semantics.
extends TestCase

const BATTLE_SCENE: String = "res://ui/battle_scene.tscn"

var _battle: BattleScene = null


func before_each() -> void:
	tick_budget = 1200


func after_each() -> void:
	if _battle != null and is_instance_valid(_battle):
		_battle.queue_free()
	_battle = null
	get_tree().paused = false
	SlowMoDirector.cancel(&"test")
	Tuning.reset_all()
	Tuning.save_now()
	Authority.reset()


func _spawn_battle(arena_id: String = ArenaRegistry.DESERT_CANYON) -> BattleScene:
	Tuning.set_value("match.countdown_s", 0.5)
	Tuning.set_value("match.round_over_s", 0.5)
	Tuning.set_value("match.round_s", 5.0)
	Tuning.set_value("match.sudden_death_s", 2.0)
	_battle = (load(BATTLE_SCENE) as PackedScene).instantiate() as BattleScene
	_battle.configure(arena_id, VehicleRegistry.PROTOTYPE, VehicleRegistry.CRUSHER, 7, true)
	add_child(_battle)
	return _battle


func test_ko_takedown_is_not_cut_short_and_best_of_3_completes() -> void:
	var b: BattleScene = _spawn_battle()
	var mc: MatchController = b.match_controller
	var ended_events: Array[Dictionary] = []
	mc.round_ended.connect(func(w: int, hw: int, gw: int, ov: bool) -> void:
		ended_events.append({"w": w, "hw": hw, "gw": gw, "over": ov}))
	assert_eq(mc.phase, MatchController.Phase.COUNTDOWN, "starts in countdown")
	assert_true(mc.is_cars_frozen(), "cars frozen during countdown")
	# Wait for countdown (0.5 s real) -> FIGHTING.
	for _i: int in 60:
		await await_physics_frames(1)
		if mc.phase == MatchController.Phase.FIGHTING:
			break
	assert_eq(mc.phase, MatchController.Phase.FIGHTING, "entered fighting")
	assert_false(mc.is_cars_frozen(), "cars unfrozen in fight")
	# Round 0: lethal hit on P2 -> triggers Takedown slow-mo.
	var p2_hull: DamageHull = b.combat.hulls[1]
	p2_hull.apply_damage(p2_hull.max_hp + 10, "wpn:sky_mortar", b.get_car(1).global_position)
	await await_physics_frames(2)
	assert_true(SlowMoDirector.is_takedown_active(), "KO Takedown slow-mo started")
	assert_eq(mc.phase, MatchController.Phase.TAKEDOWN_WAIT, "waiting for Takedown to finish")
	assert_eq(ended_events.size(), 0, "round_over not emitted while Takedown is active")
	# Wait for Takedown slow-mo to run to its natural end (1.6 s real).
	for _i: int in 240:
		await await_process_frames(1)
		if mc.phase == MatchController.Phase.ROUND_OVER:
			break
	assert_false(SlowMoDirector.is_takedown_active(), "Takedown finished before round_over")
	assert_eq(ended_events.size(), 1, "round 0 ended")
	assert_eq(mc.host_wins, 1, "host pip 1")
	assert_eq(mc.guest_wins, 0, "guest pip 0")
	# Wait for round 1 countdown -> FIGHTING.
	for _i: int in 140:
		await await_process_frames(1)
		if mc.round_index == 1 and mc.phase == MatchController.Phase.FIGHTING:
			break
	assert_eq(mc.round_index, 1, "advanced to round 1")
	assert_eq(b.combat.hulls[1].hp, b.combat.hulls[1].max_hp, "P2 HP reset on round 1")
	# Round 1: timeout with P1 ahead in HP % -> P1 wins 2-0, match over.
	b.combat.hulls[1].apply_damage(30, "test", Vector3.ZERO)
	mc.round_time_left_s = 0.05
	for _i: int in 30:
		await await_physics_frames(1)
		if mc.phase == MatchController.Phase.MATCH_OVER:
			break
	assert_eq(mc.phase, MatchController.Phase.MATCH_OVER, "match finished at 2-0")
	assert_eq(mc.host_wins, 2, "host won 2 rounds")
	assert_eq(mc.match_winner, 0, "host is match winner")


func test_timeout_tie_enters_sudden_death_and_doubles_damage() -> void:
	var b: BattleScene = _spawn_battle()
	var mc: MatchController = b.match_controller
	for _i: int in 60:
		await await_physics_frames(1)
		if mc.phase == MatchController.Phase.FIGHTING:
			break
	assert_eq(mc.phase, MatchController.Phase.FIGHTING, "fighting")
	# Both at 100% HP -> expire round -> Sudden Death.
	mc.round_time_left_s = 0.05
	for _i: int in 20:
		await await_physics_frames(1)
		if mc.phase == MatchController.Phase.SUDDEN_DEATH:
			break
	assert_eq(mc.phase, MatchController.Phase.SUDDEN_DEATH, "entered Sudden Death on tie")
	assert_true(mc.sudden_death, "sudden_death flag set")
	var hp_before: int = b.combat.hulls[1].hp
	b.combat.hulls[1].apply_damage(10, "wpn:machine_gun", Vector3.ZERO)
	assert_eq(b.combat.hulls[1].hp, hp_before - 20, "Sudden Death doubles damage (10 -> 20)")


func test_solo_pause_pauses_tree_and_cancels_slowmo_while_2p_does_not() -> void:
	var b: BattleScene = _spawn_battle()
	var mc: MatchController = b.match_controller
	SlowMoDirector.request(&"impact", Vector3.ZERO)
	assert_true(SlowMoDirector.is_active(), "slow-mo active")
	mc.set_paused(true, false)
	assert_true(get_tree().paused, "Solo pause pauses tree")
	assert_false(SlowMoDirector.is_active(), "Solo pause resets slow-mo")
	mc.set_paused(false, false)
	assert_false(get_tree().paused, "unpaused")
	mc.set_paused(true, true)
	assert_false(get_tree().paused, "2P pause never pauses tree")
