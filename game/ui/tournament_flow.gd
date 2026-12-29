## Solo tournament flow (T-063, specs/game-design.md §1.2), used by `SceneRouter`: the ladder of
## five fights and the steps Title -> `TournamentScreen` -> Battle -> Results -> ladder ... finish.
## Public: `LADDER`, `BOSS`, `BOSS_PAINT`, `is_boss(index)`, `goto_ladder()`, `goto_garage()`,
## `goto_fight(seed)`.
class_name TournamentFlow
extends RefCounted

const SCREEN_SCENE: String = "res://ui/tournament_screen.tscn"
## In fight order. `name` = the rival's translated name.
const LADDER: Array[Dictionary] = [
	{"name": "TOUR_FOE_1", "car": VehicleRegistry.PROTOTYPE, "arena": ArenaRegistry.DESERT_CANYON,
		"difficulty": BotBrain.Difficulty.EASY},
	{"name": "TOUR_FOE_2", "car": VehicleRegistry.VIPER, "arena": ArenaRegistry.PRAIRIE_FARM,
		"difficulty": BotBrain.Difficulty.NORMAL},
	{"name": "TOUR_FOE_3", "car": VehicleRegistry.INTERCEPTOR, "arena": ArenaRegistry.PARADISE_ISLAND,
		"difficulty": BotBrain.Difficulty.NORMAL},
	{"name": "TOUR_FOE_4", "car": VehicleRegistry.BRUISER, "arena": ArenaRegistry.ROOFTOP_HELIPAD,
		"difficulty": BotBrain.Difficulty.HARD},
	{"name": "TOUR_FOE_5", "car": VehicleRegistry.CRUSHER, "arena": ArenaRegistry.SCRAPYARD_RING,
		"difficulty": BotBrain.Difficulty.HARD},
]
## The last fight: more HP (`bot.boss_hp_mult`) and its own paint.
const BOSS: int = 4
const BOSS_PAINT: Color = Color(0.95, 0.62, 0.08)

var _router: Node = null


func _init(router: Node) -> void:
	_router = router


static func is_boss(index: int) -> bool:
	return index == BOSS


func goto_ladder() -> TournamentScreen:
	var scr: TournamentScreen = (load(SCREEN_SCENE) as PackedScene).instantiate() as TournamentScreen
	scr.configure(_progress(), str(_router.get("selected_car")))
	_router.call("_swap_to", scr)
	scr.back_requested.connect(func() -> void: _router.call_deferred("goto_title"))
	scr.car_change_requested.connect(func() -> void: goto_garage.call_deferred())
	scr.fight_requested.connect(func() -> void: goto_fight.call_deferred())
	scr.restart_requested.connect(func() -> void:
		_progress().restart()
		_save()
		scr.refresh())
	return scr


## The car can change between fights: nothing in the tournament is locked.
func goto_garage() -> GarageScreen:
	var scr: GarageScreen = _router.call("goto_garage") as GarageScreen
	scr.next_label_key = "TOUR_PICK_CAR"
	scr.refresh_labels()
	for sig: Signal in [scr.car_confirmed, scr.back_requested]:
		_router.call("_disconnect_all", sig)
	scr.back_requested.connect(func() -> void: goto_ladder.call_deferred())
	scr.car_confirmed.connect(func(car_id: String) -> void:
		_router.set("selected_car", car_id)
		goto_ladder.call_deferred())
	return scr


func goto_fight(seed_val: int = 0) -> BattleScene:
	var index: int = mini(_progress().fight(), LADDER.size() - 1)
	var rival: Dictionary = LADDER[index]
	var match_seed: int = seed_val if seed_val > 0 else int(Time.get_ticks_usec() & 0x7FFFFFFF)
	var battle: BattleScene = (load("res://ui/battle_scene.tscn") as PackedScene).instantiate() as BattleScene
	battle.bot_difficulty = int(rival["difficulty"]) as BotBrain.Difficulty
	if is_boss(index):
		battle.foe_hp_scale = Tuning.get_float("bot.boss_hp_mult")
	battle.configure(str(rival["arena"]), str(_router.get("selected_car")), str(rival["car"]), match_seed)
	battle.quit_handler = func() -> void:
		_progress().record_loss(battle.match_controller.fought_s)
		_save()
		goto_ladder.call_deferred()
	_router.call("_swap_to", battle)
	_dress_rival(battle, index)
	battle.match_controller.match_finished.connect(
			func(winner: int, my_rounds: int, foe_rounds: int) -> void:
				_on_fight_finished(battle.match_controller, winner, my_rounds, foe_rounds))
	return battle


func _dress_rival(battle: BattleScene, index: int) -> void:
	var foe: ChassisPhysics = battle.get_car(BattleScene.TARGET_SLOT)
	var hud: BattleHud = battle.hud as BattleHud
	hud.top_bar.set_names(_profile().nickname, _router.tr(str(LADDER[index]["name"])))
	if is_boss(index):
		foe.get_node("Visual").call("set_paint", BOSS_PAINT)


func _on_fight_finished(mc: MatchController, winner: int, my_rounds: int, foe_rounds: int) -> void:
	var won: bool = winner == BattleScene.PLAYER_SLOT
	var stars: int = 0
	if won:
		# Every round but the won ones counts: a drawn round costs the star too.
		stars = _progress().record_win(mc.round_index + 1 - my_rounds, mc.fought_s)
	else:
		_progress().record_loss(mc.fought_s)
	if winner >= 0:
		_profile().record_match(won)
	_save()
	_goto_results.call_deferred(winner, my_rounds, foe_rounds,
			mc.total_damage[BattleScene.PLAYER_SLOT], stars)


func _goto_results(winner: int, my_rounds: int, foe_rounds: int, damage: int, stars: int) -> void:
	var scr: ResultsScreen = _router.call("goto_results", winner, my_rounds, foe_rounds, damage) as ResultsScreen
	for sig: Signal in [scr.rematch_pressed, scr.back_pressed]:
		_router.call("_disconnect_all", sig)
	scr.show_tournament(stars)
	scr.rematch_pressed.connect(func() -> void: goto_fight.call_deferred())
	scr.back_pressed.connect(func() -> void: goto_ladder.call_deferred())


func _profile() -> ProfileStore:
	return _router.get("profile") as ProfileStore


func _progress() -> TournamentProgress:
	return _profile().tournament


func _save() -> void:
	_profile().save()
