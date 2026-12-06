## Sim tests for `BotBrain` (T-018, specs/game-design.md §9):
## 1) Bot vs Bot matches complete cleanly on Desert Canyon, Scrapyard Ring and Rooftop Helipad
##    with no bot stuck > 5 s.
## 2) Hard beats Easy in >= 65% of 20 seeded matches (total run well under 90 s wall time).
extends TestCase

const BATTLE_SCENE: String = "res://ui/battle_scene.tscn"

var _battle: BattleScene = null
var _bot0: BotBrain = null


func before_each() -> void:
	tick_budget = 36000


func after_each() -> void:
	_cleanup_battle()
	Tuning.reset_all()
	Tuning.save_now()
	Authority.reset()


func _cleanup_battle() -> void:
	if _bot0 != null:
		_bot0.teardown()
		_bot0 = null
	if _battle != null and is_instance_valid(_battle):
		_battle.queue_free()
	_battle = null
	SlowMoDirector.cancel(&"test")


func test_bot_vs_bot_runs_on_all_three_arenas_without_getting_stuck() -> void:
	Tuning.set_value("match.countdown_s", 0.5)
	Tuning.set_value("match.round_over_s", 0.5)
	Tuning.set_value("match.round_s", 10.0)
	Tuning.set_value("match.sudden_death_s", 3.0)
	Tuning.set_value("match.wins_needed", 1)
	Tuning.set_value("match.max_rounds", 3)
	var arenas: PackedStringArray = PackedStringArray([
		ArenaRegistry.DESERT_CANYON, ArenaRegistry.SCRAPYARD_RING, ArenaRegistry.ROOFTOP_HELIPAD,
	])
	for arena_id: String in arenas:
		var res: Dictionary = await _run_match(arena_id, BotBrain.Difficulty.NORMAL,
				BotBrain.Difficulty.NORMAL, 11, 3400)
		assert_true(bool(res["finished"]), "%s bot match completed" % arena_id)
		assert_true(float(res["max_stuck_s"]) <= 5.0,
				"%s no bot stuck > 5 s (got %.2f s)" % [arena_id, float(res["max_stuck_s"])])
		_cleanup_battle()
		await await_process_frames(2)


func test_hard_beats_easy_in_at_least_65_percent_of_20_seeded_matches() -> void:
	Tuning.set_value("match.countdown_s", 0.5)
	Tuning.set_value("match.round_over_s", 0.5)
	Tuning.set_value("match.round_s", 18.0)
	Tuning.set_value("match.sudden_death_s", 4.0)
	Tuning.set_value("match.wins_needed", 1)
	var hard_wins: int = 0
	var total: int = 20
	for i: int in total:
		var hard_slot: int = i % 2  # alternate slots so spawns are symmetric
		var d0: BotBrain.Difficulty = BotBrain.Difficulty.HARD if hard_slot == 0 else BotBrain.Difficulty.EASY
		var d1: BotBrain.Difficulty = BotBrain.Difficulty.HARD if hard_slot == 1 else BotBrain.Difficulty.EASY
		var res: Dictionary = await _run_match(ArenaRegistry.DESERT_CANYON, d0, d1, 100 + i, 1600)
		if int(res["winner"]) == hard_slot:
			hard_wins += 1
		_cleanup_battle()
		await await_process_frames(1)
	var rate: float = float(hard_wins) / float(total)
	print("bot Hard vs Easy: %d/%d (%.0f%%)" % [hard_wins, total, rate * 100.0])
	assert_true(rate >= 0.65, "Hard beats Easy in >= 65%% of 20 matches (got %d/%d)" % [hard_wins, total])


func _run_match(arena_id: String, d0: BotBrain.Difficulty, d1: BotBrain.Difficulty,
		seed_val: int, max_ticks: int) -> Dictionary:
	_battle = (load(BATTLE_SCENE) as PackedScene).instantiate() as BattleScene
	_battle.bot_difficulty = d1
	_battle.configure(arena_id, VehicleRegistry.PROTOTYPE, VehicleRegistry.PROTOTYPE, seed_val, true)
	add_child(_battle)
	var layout: Dictionary = _battle.arena.get("layout") as Dictionary
	_bot0 = BotBrain.new()
	_bot0.setup(0, _battle.get_car(1), _battle.combat, ArenaBuilder.waypoints(layout), d0, seed_val)
	_battle.set_car_driver(0, _bot0)
	var anchors: Array[Vector3] = [_battle.get_car(0).global_position, _battle.get_car(1).global_position]
	var stuck: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
	var max_stuck: float = 0.0
	var mc: MatchController = _battle.match_controller
	for _t: int in max_ticks:
		await await_physics_frames(1)
		if mc.phase == MatchController.Phase.MATCH_OVER:
			break
		if mc.phase == MatchController.Phase.FIGHTING or mc.phase == MatchController.Phase.SUDDEN_DEATH:
			for s: int in 2:
				var p: Vector3 = _battle.get_car(s).global_position
				if Vector2(p.x - anchors[s].x, p.z - anchors[s].z).length() >= 1.5:
					anchors[s] = p
					stuck[s] = 0.0
				else:
					stuck[s] += 1.0 / 60.0
					max_stuck = maxf(max_stuck, stuck[s])
	return {
		"finished": mc.phase == MatchController.Phase.MATCH_OVER,
		"winner": mc.match_winner,
		"max_stuck_s": max_stuck,
	}


func test_bruiser_escapes_desert_canyon_ramp_mesa_pocket() -> void:
	Tuning.set_value("match.countdown_s", 0.1)
	_battle = (load(BATTLE_SCENE) as PackedScene).instantiate() as BattleScene
	_battle.bot_difficulty = BotBrain.Difficulty.NORMAL
	_battle.configure(ArenaRegistry.DESERT_CANYON, VehicleRegistry.INTERCEPTOR,
			VehicleRegistry.BRUISER, 42, true)
	add_child(_battle)
	await await_physics_frames(12)
	var bot_car: ChassisPhysics = _battle.get_car(1)
	var pocket := Vector3(-8.5, 1.0, -15.0)
	for yaw: float in [PI, -PI * 0.5]:  # nose into mesa cliff, and sideways nose into ramp wall
		bot_car.global_position = pocket
		bot_car.global_rotation = Vector3(0.0, yaw, 0.0)
		bot_car.linear_velocity = Vector3.ZERO
		bot_car.angular_velocity = Vector3.ZERO
		var max_escape: float = 0.0
		for _t: int in 300:  # 5 s at 60 Hz
			await await_physics_frames(1)
			var d: float = Vector2(bot_car.global_position.x - pocket.x,
					bot_car.global_position.z - pocket.z).length()
			max_escape = maxf(max_escape, d)
		print("bruiser pocket escape (yaw=%.2f): %.1f m (end pos=%s)" % [yaw, max_escape, bot_car.global_position])
		assert_true(max_escape >= 12.0,
				"Bruiser must escape ramp-mesa L-pocket (yaw=%.2f) within 5 s (got %.1f m)" % [yaw, max_escape])
