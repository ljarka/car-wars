## Sim test for the Solo tournament (T-063): Title -> ladder -> five fights -> finish, with a lost
## and an abandoned try, the boss's HP and the way back to the ladder.
extends TestCase

const TEST_PROFILE: String = "user://test_tournament_flow_profile.json"

var _host: Node = null
var _saved_profile: ProfileStore = null
var _saved_car: String = ""


func before_each() -> void:
	tick_budget = 1200
	_saved_profile = SceneRouter.profile
	_saved_car = SceneRouter.selected_car
	SceneRouter.profile = ProfileStore.new(TEST_PROFILE)
	_host = Node.new()
	add_child(_host)
	SceneRouter.set_host(_host)


func after_each() -> void:
	SceneRouter.clear_host()
	SceneRouter.profile = _saved_profile
	SceneRouter.selected_car = _saved_car
	_host.queue_free()
	_host = null
	Tuning.reset_all()
	Tuning.save_now()
	Authority.reset()
	if FileAccess.file_exists(TEST_PROFILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PROFILE))


func _run() -> TournamentProgress:
	return SceneRouter.profile.tournament


func _press(path: String) -> void:
	(SceneRouter.current_screen.get_node(path) as Button).pressed.emit()
	await await_process_frames(3)


## Ends the running fight (deferred to Results) as if the last round had just been decided.
func _end_fight(winner: int, my_rounds: int, foe_rounds: int) -> void:
	var mc: MatchController = (SceneRouter.current_screen as BattleScene).match_controller
	mc.round_index = my_rounds + foe_rounds - 1
	mc.match_finished.emit(winner, my_rounds, foe_rounds)
	await await_process_frames(3)


func test_whole_tournament_from_the_title() -> void:
	SceneRouter.goto_title()
	await await_process_frames(2)
	await _press("Safe/VBox/Center/Card/CardBox/TournamentBtn")
	assert_true(SceneRouter.current_screen is TournamentScreen, "the title opens the ladder")
	assert_eq(TournamentFlow.LADDER.size(), TournamentProgress.FIGHTS, "one ladder entry per fight")

	# The car is picked in the Garage and brings the player back to the ladder.
	await _press("Safe/VBox/Footer/CarBtn")
	var garage: GarageScreen = SceneRouter.current_screen as GarageScreen
	garage.select_car(VehicleRegistry.VIPER)
	await _press("Safe/VBox/Body/InfoCard/InfoBox/NextBtn")
	assert_eq((SceneRouter.current_screen as TournamentScreen).car_id, VehicleRegistry.VIPER, "new car")

	# Fight 1: abandoned from Pause, then lost, then won.
	await _press("Safe/VBox/Footer/FightBtn")
	(SceneRouter.current_screen as BattleScene).get_node("Pause").emit_signal("quit_requested")
	await await_process_frames(3)
	assert_true(SceneRouter.current_screen is TournamentScreen, "quitting returns to the ladder")
	assert_eq(_run().failed_tries, 1, "an abandoned fight is a used try")
	await _press("Safe/VBox/Footer/FightBtn")
	await _end_fight(BattleScene.TARGET_SLOT, 1, 2)
	assert_eq(_run().failed_tries, 2, "a lost fight is a used try")
	await _press("Safe/Center/Card/Box/BtnRow/RematchBtn")
	assert_eq((SceneRouter.current_screen as BattleScene).arena_id,
			str(TournamentFlow.LADDER[0]["arena"]), "the same fight again")
	await _end_fight(BattleScene.PLAYER_SLOT, 2, 0)
	assert_eq(_run().stars, PackedInt32Array([2]), "2 stars after lost tries")
	assert_false((SceneRouter.current_screen.get_node("Safe/Center/Card/Box/BtnRow/RematchBtn") as Button).visible,
			"a won fight only goes on")
	await _press("Safe/Center/Card/Box/BtnRow/BackBtn")

	for i: int in range(1, TournamentProgress.FIGHTS):
		assert_true(SceneRouter.current_screen is TournamentScreen, "back on the ladder")
		await _press("Safe/VBox/Footer/FightBtn")
		var battle: BattleScene = SceneRouter.current_screen as BattleScene
		var rival: Dictionary = TournamentFlow.LADDER[i]
		assert_eq(battle.arena_id, str(rival["arena"]), "arena %d" % i)
		assert_eq(battle.get_car(0).vehicle_id, VehicleRegistry.VIPER, "player's car %d" % i)
		assert_eq(battle.get_car(1).vehicle_id, str(rival["car"]), "rival's car %d" % i)
		assert_eq(int(battle.bots[0].difficulty), int(rival["difficulty"]), "level %d" % i)
		var base_hp: int = Tuning.get_int("vehicles.%s.max_hp" % str(rival["car"]))
		var mult: float = Tuning.get_float("bot.boss_hp_mult") if TournamentFlow.is_boss(i) else 1.0
		assert_eq(battle.combat.hulls[1].hp, roundi(base_hp * mult), "rival's HP %d" % i)
		await _end_fight(BattleScene.PLAYER_SLOT, 2, 1 if i == 1 else 0)
		await _press("Safe/Center/Card/Box/BtnRow/BackBtn")

	assert_true(_run().is_complete(), "tournament won")
	assert_eq(_run().stars, PackedInt32Array([2, 2, 3, 3, 3]), "stars per fight")
	assert_eq(_run().best_stars, 13, "record saved")
	assert_eq(SceneRouter.profile.wins, 5, "fights count in the career")
	assert_eq(SceneRouter.profile.losses, 1, "so do lost ones")
	await _press("Safe/VBox/Footer/FightBtn")
	assert_true(SceneRouter.current_screen is TournamentScreen, "a new tournament starts on the ladder")
	assert_eq(_run().fight(), 0, "from the first fight")
	assert_eq(_run().best_stars, 13, "with the record kept")


func test_start_over_asks_first_and_fighting_time_runs_only_in_the_fight() -> void:
	Tuning.set_value("match.countdown_s", 1.0)
	_run().record_win(0, 10.0)
	SceneRouter.tournament.goto_ladder()
	await await_process_frames(2)
	await _press("Safe/VBox/Footer/RestartBtn")
	assert_eq(_run().fight(), 1, "the first tap only asks")
	await _press("Safe/VBox/Footer/RestartBtn")
	assert_eq(_run().fight(), 0, "the second one starts over")

	var battle: BattleScene = SceneRouter.tournament.goto_fight(7)
	await await_physics_frames(30)
	assert_near(battle.match_controller.fought_s, 0.0, 0.001, "not during the countdown")
	await await_physics_frames(90)
	assert_near(battle.match_controller.fought_s, 1.0, 0.15, "one second into the fight")
