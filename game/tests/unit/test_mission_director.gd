## T-054: `MissionDirector` flow — pass with stars, wrong answer + one retry, level up/down, summary.
extends TestCase

const PROFILE_PATH: String = "user://test_mission_profile.json"

var _missions: Array[Dictionary] = [
	{"id": "gate", "kind": "pick_zone", "pos": [0, 0, 0], "yaw_deg": 0, "par_s": 30,
		"text": {"pl": "Bramka {q}", "en": "Gate {q}"}},
	{"id": "reach", "kind": "reach_zone", "pos": [50, 0, 0], "radius_m": 5.0,
		"text": {"pl": "Jedź", "en": "Go"}},
]


func _settle(d: MissionDirector) -> void:
	for _i: int in MissionDirector.SETTLE_TICKS:
		d.tick(Vector3(9999, 0, 9999), 0.0)


func _director() -> MissionDirector:
	var p := ProfileStore.new(PROFILE_PATH)
	var d := MissionDirector.new()
	d.setup(_missions, p, Transform3D.IDENTITY, 3)
	return d


func _lane_pos(d: MissionDirector, right: bool) -> Vector3:
	var lane_w: float = Tuning.get_float("match.mission_gate_lane_width_m")
	for i: int in d.quiz.choices.size():
		if (d.quiz.choices[i] == d.quiz.answer) == right:
			return Vector3((i - 1) * lane_w, 0.3, 0.0)
	return Vector3.ZERO


func after_each() -> void:
	if FileAccess.file_exists(PROFILE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PROFILE_PATH))


func test_pass_gives_stars_and_saves() -> void:
	var d: MissionDirector = _director()
	var results: Array[Dictionary] = []
	d.result_shown.connect(func(info: Dictionary) -> void: results.append(info))
	d.show_mission(0)
	assert_eq(d.phase, MissionDirector.Phase.RUNNING, "starts running directly without modal intro")
	_settle(d)
	d.tick(_lane_pos(d, true), 1.0)
	assert_eq(results.size(), 1, "one result")
	assert_true(bool(results[0]["passed"]), "passed")
	assert_eq(int(results[0]["stars"]), 3, "fast + no mistakes = 3 stars")
	assert_eq(int(d.profile.mission_stars["gate"]), 3, "saved best stars")
	d.queue_free()


func test_wrong_then_retry_same_question() -> void:
	var d: MissionDirector = _director()
	var results: Array[Dictionary] = []
	d.result_shown.connect(func(info: Dictionary) -> void: results.append(info))
	d.show_mission(0)
	var eq: String = d.quiz.equation()
	d.go()
	_settle(d)
	d.tick(_lane_pos(d, false), 1.0)
	assert_false(bool(results[0]["passed"]), "wrong lane")
	assert_eq(str(results[0]["equation"]), eq, "the right result is shown")
	assert_true(bool(results[0]["can_retry"]), "first miss can retry")
	d.retry()
	_settle(d)
	assert_eq(d.quiz.equation(), eq, "same equation on retry")
	d.tick(_lane_pos(d, false), 1.0)
	assert_false(bool(results[1]["can_retry"]), "second miss: only NEXT")
	d.next()
	assert_eq(d.index, 1, "next mission")
	d.queue_free()


func test_level_up_and_down() -> void:
	var d: MissionDirector = _director()
	var up: int = Tuning.get_int("match.mission_level_up_streak")
	for _i: int in up:
		d.show_mission(0)
		d.go()
		_settle(d)
		d.tick(_lane_pos(d, true), 1.0)
	assert_eq(d.profile.learn_level, 2, "level up after a streak")
	for _i: int in Tuning.get_int("match.mission_level_down_streak"):
		d.show_mission(0)
		d.go()
		_settle(d)
		d.tick(_lane_pos(d, false), 1.0)
	assert_eq(d.profile.learn_level, 1, "level down after misses")
	d.queue_free()


func test_summary_and_spawn() -> void:
	var d: MissionDirector = _director()
	var summary: Array[int] = []
	d.summary_shown.connect(func(s: int, mx: int) -> void: summary.append_array([s, mx]))
	d.show_mission(1)
	d.go()
	_settle(d)
	d.tick(Vector3(50.0, 0.5, 1.0), 1.0)
	d.next()
	assert_eq(d.phase, MissionDirector.Phase.SUMMARY, "after the last mission")
	assert_eq(summary, [2, 6], "no par: 2 stars of 6")
	var xf: Transform3D = d.spawn_of({"spawn": {"pos": [1, 2, 3], "yaw_deg": 90}})
	assert_eq(xf.origin, Vector3(1, 2, 3), "mission spawn")
	d.queue_free()


func test_paint_shop_price_survives_a_wreck() -> void:
	var d := MissionDirector.new()
	d.setup([{"id": "shop", "kind": "paint_shop", "shop_pos": [0, 0, 0], "price_range": [12, 12],
			"coins": [], "text": {"pl": "Lakiernia", "en": "Shop"}}] as Array[Dictionary],
			ProfileStore.new(PROFILE_PATH), Transform3D.IDENTITY, 3)
	d.show_mission(0)
	assert_eq(d.goal.price, 12, "drawn price")
	d.restart_attempt()
	assert_eq(d.goal.price, 12, "same price after a wreck")
	d.free()
