## Mission Mode state machine (T-054): INTRO (read the task, press GO) → RUNNING (drive; `tick` +
## sim events feed the `MissionGoal`) → RESULT (stars, or the right result + one retry of the same
## equation) → next mission … → SUMMARY. No time pressure: `par_s` only earns a bonus star.
## Owns no nodes: the host scene moves the car on `reset_requested` and draws signals in the HUD.
## Public: `Phase`, `phase`, `missions`, `index`, `goal`, `quiz`, `attempt`, `elapsed_s`, `profile`,
## signals `mission_shown(index, total, text)`, `goal_started(goal)`, `progress_changed(goal)`,
## `result_shown(info)`, `summary_shown(stars, max_stars)`, `reset_requested(spawn)`;
## `setup(missions, profile, default_spawn, seed)`, `show_mission(i)`, `go()`, `press_done()`,
## `retry()`, `next()`, `restart_attempt()`, `tick(car_pos, delta)`, `on_sim_event(kind, data)`,
## `spawn_of(mission) -> Transform3D`, static `stars_for(passed, mistakes, elapsed_s, par_s)`.
class_name MissionDirector
extends Node

enum Phase { INTRO, RUNNING, RESULT, SUMMARY }

## Physics ticks ignored after `reset_requested`: the car's teleport (`queue_correction`) lands on the
## next tick, so the first ticks still see the old spot (a retry would re-pick the wrong lane).
const SETTLE_TICKS: int = 3
## Seconds the top-bar result banner stays visible before auto-advancing / retrying.
const RESULT_BANNER_S: float = 2.5

signal mission_shown(index: int, total: int, text: String)
signal goal_started(goal: MissionGoal)
signal progress_changed(goal: MissionGoal)
## `{passed, stars, equation, kind, count, picked, can_retry, mistakes}`.
signal result_shown(info: Dictionary)
signal summary_shown(stars: int, max_stars: int)
signal reset_requested(spawn: Transform3D)

var phase: Phase = Phase.INTRO
var missions: Array[Dictionary] = []
var index: int = 0
var goal: MissionGoal = null
var quiz: MathQuiz = null
var attempt: int = 0
var elapsed_s: float = 0.0
var profile: ProfileStore = null

var _default_spawn: Transform3D = Transform3D.IDENTITY
var _rng := RandomNumberGenerator.new()
var _mistakes: int = 0
var _streak_ok: int = 0
var _streak_bad: int = 0
var _session_stars: Dictionary = {}
var _settle_left: int = 0
var _result_left: float = 0.0
var _last_can_retry: bool = false
var _mission_price: int = 0


func setup(p_missions: Array[Dictionary], p_profile: ProfileStore, default_spawn: Transform3D,
		seed_val: int = 1) -> void:
	missions = p_missions
	profile = p_profile
	_default_spawn = default_spawn
	_rng.seed = seed_val


static func stars_for(passed: bool, mistakes: int, p_elapsed_s: float, par_s: float) -> int:
	if not passed:
		return 0
	return 1 + (1 if mistakes == 0 else 0) + (1 if par_s > 0.0 and p_elapsed_s <= par_s else 0)


func spawn_of(mission: Dictionary) -> Transform3D:
	var sp: Variant = mission.get("spawn", null)
	if not (sp is Dictionary):
		return _default_spawn
	var d: Dictionary = sp
	var p: Array = d.get("pos", [0, 0, 0])
	return Transform3D(Basis(Vector3.UP, deg_to_rad(float(d.get("yaw_deg", 0.0)))),
			Vector3(float(p[0]), float(p[1]), float(p[2])))


## Starts mission `i` immediately in RUNNING (top bar shows the task; no blocking modal card).
func show_mission(i: int) -> void:
	if i >= missions.size():
		_finish()
		return
	index = i
	attempt = 0
	_mistakes = 0
	elapsed_s = 0.0
	var m: Dictionary = missions[i]
	quiz = null
	_mission_price = 0
	if MissionGoal.uses_math(m):
		var r: Vector2i = MissionGoal.quiz_range(m)
		quiz = MathQuiz.make(_level(), _rng, r.x, r.y)
	elif str(m.get("kind", "")) == "paint_shop":
		var pr: Array = m.get("price_range", [5, 14]) as Array
		_mission_price = int(m.get("price", _rng.randi_range(int(pr[0]), int(pr[1]))))
	phase = Phase.INTRO
	mission_shown.emit(index, missions.size(), MissionCatalog.text_for(m, quiz))
	_start_goal(i == 0 or m.has("spawn"))


## Starts the current mission goal (no-op if already running).
func go() -> void:
	if phase != Phase.INTRO:
		return
	_start_goal(true)


func _start_goal(teleport: bool) -> void:
	goal = _create_goal()
	phase = Phase.RUNNING
	_settle_left = SETTLE_TICKS if teleport else 0
	if teleport:
		reset_requested.emit(spawn_of(missions[index]))
	goal_started.emit(goal)


## The current mission's goal; the drawn paint-shop price stays the same on every attempt.
func _create_goal() -> MissionGoal:
	var spec: Dictionary = missions[index]
	if _mission_price > 0:
		spec = spec.duplicate()
		spec["price"] = _mission_price
	return MissionGoal.create(spec, quiz)


## Wrecked or stuck: back to the spawn, same attempt, no penalty.
func restart_attempt() -> void:
	if phase != Phase.RUNNING:
		return
	goal = _create_goal()
	_settle_left = SETTLE_TICKS
	reset_requested.emit(spawn_of(missions[index]))
	goal_started.emit(goal)


func press_done() -> void:
	if phase == Phase.RUNNING and goal != null:
		goal.press_done()
		_check_goal()


func pick_color() -> void:
	if phase == Phase.RUNNING and goal != null:
		goal.pick_color()
		_check_goal()


func retry() -> void:
	if phase != Phase.RESULT:
		return
	attempt += 1
	phase = Phase.INTRO
	go()


func next() -> void:
	if phase == Phase.RESULT:
		show_mission(index + 1)


func tick(car_pos: Vector3, delta: float) -> void:
	if phase == Phase.RESULT:
		_result_left -= delta
		if _result_left <= 0.0:
			if _last_can_retry:
				retry()
			else:
				next()
		return
	if phase != Phase.RUNNING or goal == null:
		return
	if _settle_left > 0:
		_settle_left -= 1
		return
	elapsed_s += delta
	var before: int = goal.count
	var stage_before: int = goal.stage
	goal.tick(car_pos)
	if goal.count != before or goal.stage != stage_before:
		progress_changed.emit(goal)
	_check_goal()


func on_sim_event(kind: StringName, data: Dictionary) -> void:
	if phase != Phase.RUNNING or goal == null:
		return
	var before: int = goal.count
	var had_pickup: bool = goal.has_pickup
	match kind:
		&"prop_destroyed":
			goal.on_prop_destroyed(str(data.get("kind", "")))
		&"pickup_collected":
			goal.on_pickup(str(data.get("kind", "")))
	if goal.count != before or goal.has_pickup != had_pickup:
		progress_changed.emit(goal)
	_check_goal()


func _check_goal() -> void:
	if goal == null or not goal.is_over():
		return
	var passed: bool = goal.state == MissionGoal.State.PASSED
	var m: Dictionary = missions[index]
	if not passed:
		_mistakes += 1
	if quiz != null:
		_track_level(passed)
	var stars: int = stars_for(passed, _mistakes, elapsed_s, float(m.get("par_s", 0.0)))
	if passed:
		var id: String = str(m.get("id", ""))
		_session_stars[id] = maxi(int(_session_stars.get(id, 0)), stars)
		if profile != null:
			profile.mission_stars[id] = maxi(int(profile.mission_stars.get(id, 0)), stars)
	_save()
	phase = Phase.RESULT
	_result_left = RESULT_BANNER_S
	_last_can_retry = not passed and attempt == 0
	var eq_str: String = quiz.equation() if quiz != null else ("%d zł" % goal.price if goal.kind == "paint_shop" else "")
	result_shown.emit({
		"passed": passed, "stars": stars, "equation": eq_str,
		"kind": goal.kind, "count": goal.count, "picked": goal.picked_value,
		"can_retry": _last_can_retry, "mistakes": _mistakes,
	})


func _track_level(passed: bool) -> void:
	if passed:
		_streak_ok += 1
		_streak_bad = 0
		if _streak_ok >= Tuning.get_int("match.mission_level_up_streak"):
			_streak_ok = 0
			_set_level(_level() + 1)
	else:
		_streak_bad += 1
		_streak_ok = 0
		if _streak_bad >= Tuning.get_int("match.mission_level_down_streak"):
			_streak_bad = 0
			_set_level(_level() - 1)


func _level() -> int:
	return MathQuiz.clamp_level(profile.learn_level if profile != null else 1)


func _set_level(v: int) -> void:
	if profile != null:
		profile.learn_level = MathQuiz.clamp_level(v)


func _save() -> void:
	if profile != null:
		profile.save()


func _finish() -> void:
	phase = Phase.SUMMARY
	var total: int = 0
	for v: Variant in _session_stars.values():
		total += int(v)
	summary_shown.emit(total, missions.size() * 3)
