## Best-of-3 match state machine (T-017a, specs/game-design.md §1.1, §4.3, §8, ADR 0015).
## Authority-only transitions; `3-2-1` and `round_over` run on `RealClock`, round timer on
## `SimClock`. Waits for Takedown slow-mo before `round_over`. Registers snapshot writer/reader
## for `match_phase`, `round_index`, `round_time_ms` and `SnapshotState.Flag.FROZEN` (bit 10).
## Public: `Phase`, `phase`, `round_index`, `round_time_left_s`, `countdown_left_s`,
## `host_wins`, `guest_wins`, `match_winner`, `total_damage`, `sudden_death`, `setup(...)`,
## `teardown()`, `start_match(match_id)`, `start_from_net(match_start)`, `is_cars_frozen()`,
## `set_paused(on, is_networked)`.
class_name MatchController
extends Node

signal phase_changed(new_phase: Phase)
signal countdown_tick(seconds_left: int)
signal round_started(round_index: int)
signal round_ended(winner_slot: int, host_wins: int, guest_wins: int, match_over: bool)
signal match_finished(match_winner: int, host_wins: int, guest_wins: int)

enum Phase {
	IDLE = 0, COUNTDOWN = 1, FIGHTING = 2, SUDDEN_DEATH = 3,
	TAKEDOWN_WAIT = 4, ROUND_OVER = 5, MATCH_OVER = 6,
}

var phase: Phase = Phase.IDLE
var round_index: int = 0
var round_time_left_s: float = 0.0
var countdown_left_s: float = 0.0
var host_wins: int = 0
var guest_wins: int = 0
var match_winner: int = RoundRules.DRAW
var total_damage: PackedInt32Array = PackedInt32Array([0, 0])
var sudden_death: bool = false

var _cars: Array[ChassisPhysics] = []
var _combat: CombatRig = null
var _meters: Array[BoostMeter] = []
var _spawns: Array[Transform3D] = []
var _controller: PlayerInputController = null
var _camera: ChaseCamera = null
var _auth: Node = null
var _active: bool = false
var _writer_cb: Callable = Callable()
var _reader_cb: Callable = Callable()
var _phase_end_ms: float = 0.0
var _last_countdown_int: int = -1
var _calibrated_this_round: bool = false
var _pending_winner: int = RoundRules.DRAW
var _guest_round_index: int = -1


func setup(cars: Array[ChassisPhysics], combat: CombatRig, meters: Array[BoostMeter],
		spawns: Array[Transform3D], controller: PlayerInputController = null,
		camera: ChaseCamera = null, authority: Node = null) -> void:
	teardown()
	_cars = cars
	_combat = combat
	_meters = meters
	_spawns = spawns
	_controller = controller
	_camera = camera
	_auth = authority if authority != null else Authority
	_writer_cb = Callable(self, "_write_snapshot")
	_reader_cb = Callable(self, "_read_snapshot")
	_auth.register_snapshot_writer(_writer_cb)
	_auth.register_snapshot_reader(_reader_cb)
	_auth.sim_event.connect(_on_sim_event)
	_active = true
	_guest_round_index = -1


func teardown() -> void:
	if not _active:
		return
	_active = false
	if _auth != null and is_instance_valid(_auth):
		if _writer_cb.is_valid(): _auth.unregister_snapshot_writer(_writer_cb)
		if _reader_cb.is_valid(): _auth.unregister_snapshot_reader(_reader_cb)
		if _auth.sim_event.is_connected(_on_sim_event): _auth.sim_event.disconnect(_on_sim_event)
	OrientationLock.apply(false)
	_set_cars_frozen(false)
	_cars = []; _combat = null; _meters = []; _spawns = []
	_controller = null; _camera = null; _auth = null


func _exit_tree() -> void:
	teardown()


func is_cars_frozen() -> bool:
	return phase == Phase.COUNTDOWN or phase == Phase.IDLE


func start_match(match_id: String = "") -> void:
	if _auth == null or not _auth.require(&"start_match"):
		return
	_reset_scores(match_id)
	_begin_round()


## Net session hook (T-022): Host starts the match; Guest prepares to receive snapshots/events.
func start_from_net(match_start: Dictionary) -> void:
	_reset_scores(str(match_start.get("match_id", "")))
	if _auth != null and _auth.is_authority:
		_begin_round()
	else:
		_set_phase(Phase.COUNTDOWN)
		_set_cars_frozen(true)


func _reset_scores(match_id: String) -> void:
	if _auth != null and not match_id.is_empty():
		_auth.begin_match(match_id)
	host_wins = 0; guest_wins = 0; round_index = 0; _guest_round_index = -1
	match_winner = RoundRules.DRAW
	total_damage = PackedInt32Array([0, 0])


func set_paused(on: bool, is_networked: bool = false) -> void:
	if is_networked:
		return
	if on:
		SlowMoDirector.cancel(&"pause")
	get_tree().paused = on


func _begin_round() -> void:
	sudden_death = false
	_pending_winner = RoundRules.DRAW
	_calibrated_this_round = false
	_reset_round_entities()
	round_time_left_s = Tuning.get_float("match.round_s")
	countdown_left_s = Tuning.get_float("match.countdown_s")
	_phase_end_ms = RealClock.now_ms() + countdown_left_s * 1000.0
	_last_countdown_int = ceili(countdown_left_s)
	_set_cars_frozen(true)
	OrientationLock.apply(true)
	_set_phase(Phase.COUNTDOWN)
	countdown_tick.emit(_last_countdown_int)
	_auth.emit(&"round_start", {"round_index": round_index, "spawn_slots": 0})
	round_started.emit(round_index)


func _reset_round_entities() -> void:
	for slot: int in _cars.size():
		if slot < _spawns.size():
			var st: CarState = CarState.from_transform(_spawns[slot], Vector3.ZERO, Vector3.ZERO)
			_cars[slot].queue_correction(st, 1.0)
			_cars[slot].reset_physics_interpolation()
		_cars[slot].boosting = false
		if slot < _meters.size():
			_meters[slot].reset_round()
	if _combat != null and _auth != null and _auth.is_authority:
		_combat.reset_round()
	if _controller != null:
		_controller.slider.reset(); _controller.stick.reset()
	if _camera != null:
		_camera.snap()


func _process(_delta: float) -> void:
	if not _active or _auth == null or not _auth.is_authority:
		return
	var now: float = RealClock.now_ms()
	if phase == Phase.COUNTDOWN:
		countdown_left_s = maxf(0.0, (_phase_end_ms - now) / 1000.0)
		var sec: int = ceili(countdown_left_s)
		if sec != _last_countdown_int:
			_last_countdown_int = sec
			countdown_tick.emit(sec)
		if not _calibrated_this_round and countdown_left_s <= 1.0:
			_calibrated_this_round = true
			if _controller != null:
				_controller.calibrate()
		if now >= _phase_end_ms:
			_set_cars_frozen(false)
			_set_phase(Phase.FIGHTING)
	elif phase == Phase.TAKEDOWN_WAIT:
		if not SlowMoDirector.is_takedown_active():
			_finish_round(_pending_winner)
	elif phase == Phase.ROUND_OVER:
		if now >= _phase_end_ms:
			round_index += 1
			_begin_round()


func _physics_process(delta: float) -> void:
	if not _active or _auth == null or not _auth.is_authority:
		return
	if phase != Phase.FIGHTING and phase != Phase.SUDDEN_DEATH:
		return
	if _combat == null or _combat.hulls.size() < 2:
		return
	var h0: DamageHull = _combat.hulls[0]
	var h1: DamageHull = _combat.hulls[1]
	var ko: Dictionary = RoundRules.ko_winner(h0.hp, h1.hp)
	if ko["decided"]:
		_pending_winner = int(ko["winner"])
		if SlowMoDirector.is_takedown_active():
			_set_phase(Phase.TAKEDOWN_WAIT)
		else:
			_finish_round(_pending_winner)
		return
	round_time_left_s = maxf(0.0, round_time_left_s - delta)
	if round_time_left_s <= 0.0:
		var res: Dictionary = RoundRules.timeout_winner(h0.hp, h0.max_hp, h1.hp, h1.max_hp, sudden_death)
		if res["start_sudden_death"]:
			sudden_death = true
			round_time_left_s = Tuning.get_float("match.sudden_death_s")
			_set_phase(Phase.SUDDEN_DEATH)
		else:
			_finish_round(int(res["winner"]))


func _finish_round(winner: int) -> void:
	var res: Dictionary = RoundRules.apply_round_result(
			PackedInt32Array([host_wins, guest_wins]), winner, round_index, total_damage,
			Tuning.get_int("match.wins_needed"), Tuning.get_int("match.max_rounds"))
	host_wins = int(res["host_wins"])
	guest_wins = int(res["guest_wins"])
	var over: bool = bool(res["match_over"])
	match_winner = int(res["match_winner"])
	_auth.emit(&"round_over", {
		"winner_slot": winner, "host_wins": host_wins, "guest_wins": guest_wins, "match_over": over,
	})
	round_ended.emit(winner, host_wins, guest_wins, over)
	if over:
		OrientationLock.apply(false)
		_set_phase(Phase.MATCH_OVER)
		match_finished.emit(match_winner, host_wins, guest_wins)
	else:
		_phase_end_ms = RealClock.now_ms() + Tuning.get_float("match.round_over_s") * 1000.0
		_set_phase(Phase.ROUND_OVER)


func _on_sim_event(kind: StringName, data: Dictionary) -> void:
	if kind == &"hit_confirmed":
		var target: int = int(data.get("target", -1))
		var dmg: int = int(data.get("dmg", 0))
		if target in [0, 1] and dmg > 0:
			total_damage[1 - target] += dmg
			if _auth.is_authority and phase == Phase.SUDDEN_DEATH \
					and str(data.get("source", "")) != "sudden_death" and _combat != null:
				var mult: float = Tuning.get_float("match.sudden_death_dmg_mult")
				if mult > 1.0 and _combat.hulls[target].is_alive():
					var extra: int = maxi(1, roundi(float(dmg) * (mult - 1.0)))
					_combat.hulls[target].apply_damage(extra, "sudden_death",
							data.get("pos", Vector3.ZERO) as Vector3)
	elif not _auth.is_authority:
		if kind == &"round_start":
			round_index = int(data.get("round_index", 0))
			_guest_round_index = round_index; sudden_death = false
			if _controller != null:
				_controller.slider.reset(); _controller.stick.reset()
			round_started.emit(round_index)
		elif kind == &"round_over":
			host_wins = int(data.get("host_wins", host_wins))
			guest_wins = int(data.get("guest_wins", guest_wins))
			var over: bool = bool(data.get("match_over", false))
			var winner: int = int(data.get("winner_slot", RoundRules.DRAW))
			round_ended.emit(winner, host_wins, guest_wins, over)
			if over:
				match_winner = 0 if host_wins > guest_wins else (1 if guest_wins > host_wins else RoundRules.DRAW)
				_set_phase(Phase.MATCH_OVER)
				match_finished.emit(match_winner, host_wins, guest_wins)


func _write_snapshot(state: SnapshotState) -> void:
	state.match_phase = int(phase)
	state.round_index = round_index
	state.round_time_ms = maxi(0, roundi(round_time_left_s * 1000.0))
	var frozen: bool = is_cars_frozen()
	for slot: int in mini(_cars.size(), SnapshotState.CAR_COUNT):
		state.set_flag(slot, SnapshotState.Flag.FROZEN, frozen)


func _read_snapshot(_playout: SnapshotState, newest: SnapshotState) -> void:
	if _auth == null or _auth.is_authority:
		return
	var next_phase: Phase = newest.match_phase as Phase
	if next_phase != phase:
		_set_phase(next_phase)
	sudden_death = phase == Phase.SUDDEN_DEATH
	round_time_left_s = float(newest.round_time_ms) / 1000.0
	if newest.round_index != _guest_round_index:
		_guest_round_index = newest.round_index
		round_index = newest.round_index
	for slot: int in mini(_cars.size(), SnapshotState.CAR_COUNT):
		_cars[slot].frozen_by_special = newest.has_flag(slot, SnapshotState.Flag.FROZEN)


func _set_phase(next: Phase) -> void:
	if phase == next:
		return
	phase = next
	phase_changed.emit(phase)


func _set_cars_frozen(on: bool) -> void:
	for car: ChassisPhysics in _cars:
		if car != null and is_instance_valid(car):
			car.frozen_by_special = on
