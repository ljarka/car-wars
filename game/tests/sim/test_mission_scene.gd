## T-054: `MissionScene` on Warsaw — no weapon crates, GO starts the gate mission, driving into the
## right lane passes it (stars saved), a wrong lane shows the right equation; quit signal.
extends TestCase

const PROFILE_PATH: String = "user://test_mission_scene_profile.json"

var _scene: MissionScene = null


func before_each() -> void:
	tick_budget = 1200
	_scene = (load("res://missions/mission_scene.tscn") as PackedScene).instantiate() as MissionScene
	_scene.configure(ArenaRegistry.EDUCATION_TOWN, VehicleRegistry.PROTOTYPE, ProfileStore.new(PROFILE_PATH))
	add_child(_scene)


func after_each() -> void:
	if _scene != null:
		_scene.queue_free()
		_scene = null
	await await_process_frames(2)
	if FileAccess.file_exists(PROFILE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PROFILE_PATH))


func _lane_spawn(right: bool) -> Transform3D:
	var g: MissionGoal = _scene.director.goal
	for z: Dictionary in g.zones:
		if (int(z["value"]) == g.quiz.answer) == right:
			return Transform3D(Basis.IDENTITY, (z["pos"] as Vector3) + Vector3.UP * 1.2)
	return Transform3D.IDENTITY


func test_no_weapon_crates_and_intro() -> void:
	await await_physics_frames(2)
	for pad: PickupPad in _scene.combat.pickups.pads:
		assert_true(MissionScene.PAD_KINDS.has(pad.kind), "only boost/drone pads, got %s" % pad.kind)
	assert_eq(_scene.director.phase, MissionDirector.Phase.RUNNING, "starts running directly")
	assert_false(_scene.hud.card_open(), "no blocking modal card")


func test_right_lane_passes_wrong_lane_shows_answer() -> void:
	await await_physics_frames(2)
	_scene.director.reset_requested.emit(_lane_spawn(true))
	await await_physics_frames(30)
	assert_eq(_scene.director.phase, MissionDirector.Phase.RESULT, "result banner after the lane")
	assert_eq(_scene.director.goal.state, MissionGoal.State.PASSED, "right lane passes")
	assert_false(_scene.hud.card_open(), "no modal card after passing")
	assert_true(int(_scene.profile.mission_stars.get("et_drawbridge", 0)) >= 1, "stars saved")
	_scene.director.next()
	_scene.director.show_mission(0)
	_scene.director.reset_requested.emit(_lane_spawn(false))
	await await_physics_frames(30)
	assert_eq(_scene.director.goal.state, MissionGoal.State.FAILED, "wrong lane fails")
	var top_txt: String = (_scene.hud.get("_task") as Label).text
	assert_true(top_txt.contains(_scene.director.quiz.equation()), "right equation shown in top bar: %s" % top_txt)


func test_quit_from_summary() -> void:
	var quit: Array[bool] = []
	_scene.quit_requested.connect(func() -> void: quit.append(true))
	_scene.hud.back_pressed.emit()
	assert_eq(quit.size(), 1, "MENU quits")
