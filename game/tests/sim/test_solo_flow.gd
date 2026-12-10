## Sim test for the complete Solo loop (T-020):
## Title -> Garage (all 4 cars) -> Arena Select (4 cards + difficulty) -> Battle -> Results ->
## Rematch -> Title. Verifies `Engine.time_scale` & pause reset on transitions and zero orphan nodes.
extends TestCase

const TEST_PROFILE: String = "user://test_solo_flow_profile.json"

var _host: Node = null
var _saved_profile: ProfileStore = null


func before_each() -> void:
	_saved_profile = SceneRouter.profile
	SceneRouter.profile = ProfileStore.new(TEST_PROFILE)
	_host = Node.new()
	add_child(_host)
	SceneRouter.set_host(_host)


func after_each() -> void:
	SceneRouter.clear_host()
	SceneRouter.profile = _saved_profile
	if _host != null and is_instance_valid(_host):
		_host.queue_free()
	_host = null
	Tuning.reset_all()
	Tuning.save_now()
	Authority.reset()
	var abs_p: String = ProjectSettings.globalize_path(TEST_PROFILE)
	if FileAccess.file_exists(TEST_PROFILE):
		DirAccess.remove_absolute(abs_p)


func test_solo_flow_title_to_rematch_leaves_zero_orphan_nodes() -> void:
	Tuning.set_value("match.countdown_s", 0.5)
	Tuning.set_value("match.round_over_s", 0.5)
	Tuning.set_value("match.wins_needed", 1)
	await await_process_frames(2)
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	# 1. Title -> Garage
	var title: TitleScreen = SceneRouter.goto_title()
	await await_process_frames(2)
	assert_eq(title.REF_ID, "ui:title", "starts on TitleScreen")
	title.solo_pressed.emit()
	await await_process_frames(2)
	assert_true(SceneRouter.current_screen is GarageScreen, "navigated to GarageScreen")

	# 2. Garage: inspect all 5 cars (incl. Nova), verify carousel arrows, pick Viper -> Arena Select
	var garage: GarageScreen = SceneRouter.current_screen as GarageScreen
	assert_eq(GarageScreen.ROSTER.size(), 5, "all 5 cars in Garage roster")
	assert_true(VehicleRegistry.PROTOTYPE in GarageScreen.ROSTER, "Nova (prototype) in Garage roster")
	var strip: HBoxContainer = garage.get_node("Safe/VBox/Body/LeftCol/CarouselRow/CarouselScroll/CarStrip") as HBoxContainer
	assert_eq(strip.get_child_count(), garage.car_ids().size(), "one carousel card per car (roster + installed packs)")
	var start_car: String = garage.selected_car
	garage.step_car(1)
	assert_true(garage.selected_car != start_car, "right arrow advances selection")
	assert_true(garage._drop_anim.is_falling(), "switching car drops it from above")
	await await_process_frames(35)
	assert_true(not garage._drop_anim.is_falling(), "dropped car lands on the pedestal")
	garage.step_car(-1)
	assert_eq(garage.selected_car, start_car, "left arrow returns to previous car")
	for car_id: String in GarageScreen.ROSTER:
		garage.select_car(car_id)
		await await_process_frames(1)
	garage.select_car(VehicleRegistry.VIPER)
	garage.car_confirmed.emit(VehicleRegistry.VIPER)
	await await_process_frames(2)
	assert_true(SceneRouter.current_screen is ArenaSelectScreen, "navigated to ArenaSelectScreen")

	# 3. Arena Select: one card per registered arena (+ empty filler cells, T-032), pick Prairie
	# Farm + Easy -> Battle
	var arena_sel: ArenaSelectScreen = SceneRouter.current_screen as ArenaSelectScreen
	var grid: GridContainer = arena_sel.get_node("Safe/VBox/Pager/ArenaGrid") as GridContainer
	var cards: int = 0
	for child: Node in grid.get_children():
		cards += 1 if child is PanelContainer else 0
	assert_eq(cards, ArenaRegistry.ids().size(), "one card per registered arena")
	assert_eq(grid.get_child_count() % ArenaSelectScreen.PAGE_SIZE, 0, "full pages of cells")
	arena_sel.select_arena(ArenaRegistry.PRAIRIE_FARM)
	arena_sel.select_difficulty(BotBrain.Difficulty.EASY)
	arena_sel.arena_confirmed.emit(ArenaRegistry.PRAIRIE_FARM, BotBrain.Difficulty.EASY)
	await await_process_frames(3)
	assert_true(SceneRouter.current_screen is BattleScene, "navigated to BattleScene")

	# 4. Battle: dirty time_scale & pause, then finish match -> Results
	var battle: BattleScene = SceneRouter.current_screen as BattleScene
	assert_eq(battle.arena_id, ArenaRegistry.PRAIRIE_FARM, "BattleScene uses chosen arena")
	assert_eq(battle.get_car(BattleScene.PLAYER_SLOT).vehicle_id, VehicleRegistry.VIPER,
			"BattleScene uses chosen car")
	Engine.time_scale = 0.25
	get_tree().paused = true
	battle.match_controller.match_finished.emit(BattleScene.PLAYER_SLOT, 1, 0)
	await await_process_frames(3)
	assert_true(SceneRouter.current_screen is ResultsScreen, "navigated to ResultsScreen")
	assert_near(Engine.time_scale, 1.0, 0.001, "time_scale reset on transition")
	assert_eq(get_tree().paused, false, "unpaused on transition")
	assert_eq(SceneRouter.profile.wins, 1, "win recorded in profile")

	# 5. Results -> Rematch -> Title -> cleanup
	var results: ResultsScreen = SceneRouter.current_screen as ResultsScreen
	results.rematch_pressed.emit()
	await await_process_frames(3)
	assert_true(SceneRouter.current_screen is BattleScene, "Rematch launches BattleScene")
	SceneRouter.goto_title()
	await await_process_frames(3)
	assert_true(SceneRouter.current_screen is TitleScreen, "returned to TitleScreen")
	SceneRouter.clear_host()
	await await_process_frames(3)

	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	assert_eq(orphans_after, orphans_before,
			"orphan node count unchanged (before=%d after=%d)" % [orphans_before, orphans_after])
