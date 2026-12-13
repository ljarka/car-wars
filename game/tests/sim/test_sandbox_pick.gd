## Sandbox pick (T-034): Title -> SANDBOX opens the Garage, then Arena Select in sandbox mode (test
## field card first, no difficulty, PLAY), and the Sandbox drives the chosen car on the chosen arena.
extends TestCase

const SCENE: String = "res://arenas/sandbox/sandbox.tscn"
const SETTLE_FRAMES: int = 90

var _host: Node = null


func after_each() -> void:
	SceneRouter.clear_host()
	if _host != null and is_instance_valid(_host):
		_host.queue_free()
	_host = null
	SandboxWorld.arena_id = SandboxWorld.TEST_FIELD
	SandboxVehicles.player_vehicle = VehicleRegistry.PROTOTYPE
	await await_process_frames(2)


func test_title_sandbox_picks_car_then_arena() -> void:
	tick_budget = 1200
	_host = Node.new()
	add_child(_host)
	SceneRouter.set_host(_host)
	var title: TitleScreen = SceneRouter.goto_title()
	await await_process_frames(2)
	title.sandbox_pressed.emit()
	await await_process_frames(2)
	assert_true(SceneRouter.current_screen is GarageScreen, "SANDBOX opens the Garage first")
	(SceneRouter.current_screen as GarageScreen).car_confirmed.emit(VehicleRegistry.VIPER)
	await await_process_frames(2)
	assert_true(SceneRouter.current_screen is ArenaSelectScreen, "then Arena Select")
	var sel: ArenaSelectScreen = SceneRouter.current_screen as ArenaSelectScreen
	assert_true(sel.for_sandbox, "in sandbox mode")
	assert_eq(sel.arena_ids()[0], SandboxWorld.TEST_FIELD, "test field card first")
	assert_eq(sel.arena_ids().size(), ArenaRegistry.ids().size() + 1, "every arena plus the field")
	assert_true(not (sel.get_node("Safe/VBox/Footer/DiffRow") as Control).visible, "no difficulty")
	sel.select_arena(ArenaRegistry.PRAIRIE_FARM)
	assert_eq(sel.page, sel.page_of(ArenaRegistry.PRAIRIE_FARM), "Prairie Farm's page shown")
	sel.arena_confirmed.emit(sel.selected_arena, sel.selected_difficulty)
	await await_process_frames(2)
	assert_true(SceneRouter.current_screen is Sandbox, "PLAY opens the Sandbox")
	var sb: Sandbox = SceneRouter.current_screen as Sandbox
	assert_true(sb.get_node_or_null("Arena") != null, "Warsaw arena instanced")
	assert_true(sb.get_node_or_null("Ground") == null, "test field ground removed")
	assert_eq(sb.get_car(Sandbox.PLAYER_SLOT).vehicle_id, VehicleRegistry.VIPER, "drives the Viper")
	var layout: Dictionary = SandboxWorld.arena.get("layout") as Dictionary
	assert_eq(sb.spawn_points[0].origin, ArenaBuilder.spawn_points(layout)[0].origin, "Warsaw spawn")


func test_test_field_keeps_its_own_ground() -> void:
	var sb: Sandbox = (load(SCENE) as PackedScene).instantiate() as Sandbox
	add_child(sb)
	await await_physics_frames(2)
	assert_true(sb.get_node_or_null("Ground") != null, "own ground")
	assert_true(sb.get_node_or_null("Arena") == null, "no arena")
	assert_eq(sb.spawn_points[0].origin, Vector3(0.0, 1.2, 26.0), "layout.json spawn")
	sb.queue_free()


func test_every_arena_holds_the_cars_in_the_sandbox() -> void:
	tick_budget = SETTLE_FRAMES * (ArenaRegistry.ids().size() + 1) + 200
	for id: String in ArenaRegistry.ids():
		SandboxWorld.arena_id = id
		var sb: Sandbox = (load(SCENE) as PackedScene).instantiate() as Sandbox
		add_child(sb)
		await await_physics_frames(SETTLE_FRAMES)
		for slot: int in 2:
			var car: ChassisPhysics = sb.get_car(slot)
			var fall: float = sb.spawn_points[slot].origin.y - car.global_position.y
			assert_true(fall < 2.0, "%s slot %d rests on the arena (fell %.1f m)" % [id, slot, fall])
		assert_true(SandboxWorld.waypoints() != null, "%s bot route" % id)
		sb.queue_free()
		await await_process_frames(2)
