## Capture fixture (T-063): the tournament screens. `CARWARS_TOURNAMENT` picks the state: `new`,
## `half` (default), `won` (finish + record), `result` (a won fight), `lost`, `boss` (the last fight).
extends Node


func _ready() -> void:
	SceneRouter.set_host(self)
	SceneRouter.profile = ProfileStore.new("user://tournament_capture.json")
	var run: TournamentProgress = SceneRouter.profile.tournament
	var state: String = OS.get_environment("CARWARS_TOURNAMENT")
	if state == "new":
		pass
	elif state == "won":
		for dropped: int in [0, 1, 0, 1, 0]:
			run.record_win(dropped, 95.0)
	else:
		run.best_stars = 11
		run.best_time_s = 512.0
		run.record_win(0, 81.0)
		run.record_win(1, 143.0)
		if state == "boss":
			run.record_win(0, 90.0)
			run.record_win(0, 90.0)
	_show.call_deferred(state)


func _show(state: String) -> void:
	if state == "boss":
		Tuning.set_value("match.countdown_s", 0.5)
		_stage_boss(SceneRouter.tournament.goto_fight(7))
	elif state == "result" or state == "lost":
		var won: bool = state == "result"
		var scr: ResultsScreen = SceneRouter.goto_results(0 if won else 1, 2 if won else 1, 1 if won else 2, 214)
		scr.show_tournament(2 if won else 0)
	else:
		SceneRouter.tournament.goto_ladder()


## The boss waits, side on, right in front of the player (capture with `--frames 60`). Arenas draw at
## ~1 fps without a GPU, so nothing is drawn until the last frames.
func _stage_boss(battle: BattleScene) -> void:
	RenderingServer.render_loop_enabled = false
	battle.bots[0].active = false
	while battle.match_controller.phase != MatchController.Phase.FIGHTING:
		await get_tree().physics_frame
	var ahead: Transform3D = battle.get_car(0).global_transform.translated_local(Vector3(1.5, 0.3, -11.0))
	battle.get_car(1).global_transform = ahead.rotated_local(Vector3.UP, 2.2)
	for i: int in 15:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
