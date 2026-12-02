## Autoload `SlowMoDirector` (specs/game-design.md §4.3, ADR 0002 item 3, T-012): Burnout-style
## slow-mo on **real time** (`RealClock`). Host / Solo decide; a Guest only presents.
## - KO Takedown (`slowmo.ko_*`): any `hit_confirmed` with `hp_after == 0`; always fires, ignores
##   the cooldown and overrides a running Heavy Impact; never cut short by another trigger.
## - Heavy Impact (`slowmo.impact_*`, `slowmo.cooldown_ms`): one hit or a burst (summed per target
##   over `slowmo.burst_window_ms` of sim time) of `>= slowmo.min_damage`; other features call
##   `request(&"special" | &"compactor" | &"barrels", pos)`.
## - The last `slowmo.ease_out_ms` ease back to `1.0`. `Engine.time_scale` is never set to `0`.
## - Restores `1.0` on scene change, pause, disconnect / new match (`Authority.match_id` or
##   authority change), round reset (`round_start`), `cancel()` and `_exit_tree`.
## - Every `slow_mo_trigger` (own or replicated) drives presentation: signal `started`, vignette,
##   `HapticsDirector` rumble; `ChaseCamera` / `AudioDirector` listen to `started`. On a Guest the
##   snapshot's `time_scale_percent` (applied by `GuestSession`) is the only time-scale source.
## Public: `request(reason, focus_pos) -> bool`, `cancel(why)`, `is_active()`, `is_takedown_active()`,
## `current_time_scale_percent() -> int`, `active_reason()`, `bind_authority(auth)`,
## signals `started(reason, focus_pos, time_scale, duration_real_ms)`, `ended(reason)`.
extends Node

signal started(reason: StringName, focus_pos: Vector3, time_scale: float, duration_real_ms: int)
signal ended(reason: StringName)

const MIN_SCALE: float = 0.05
const KO: StringName = &"ko"
const IMPACT: StringName = &"impact"

var _auth: Node = null
var _active: bool = false
var _reason: StringName = &""
var _scale: float = 1.0
var _end_ms: float = 0.0
var _cooldown_until_ms: float = -INF
var _sim_ms: float = 0.0
## target slot -> Array of [sim_ms, dmg] inside the burst window.
var _burst: Dictionary = {}
var _match_id: String = ""
var _was_authority: bool = true
var _scene: Node = null
var _vignette: SlowMoVignette = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_vignette = SlowMoVignette.new()
	_vignette.name = "Vignette"
	add_child(_vignette)
	bind_authority(Authority)


func _exit_tree() -> void:
	_active = false
	Engine.time_scale = 1.0


## Follows `auth` (the `Authority` autoload, or a test / loopback world's own instance).
func bind_authority(auth: Node) -> void:
	if _auth != null and is_instance_valid(_auth) and _auth.sim_event.is_connected(_on_sim_event):
		_auth.sim_event.disconnect(_on_sim_event)
	cancel(&"rebind")
	_auth = auth
	_burst.clear()
	_cooldown_until_ms = -INF
	if _auth != null:
		_auth.sim_event.connect(_on_sim_event)
		_match_id = str(_auth.match_id)
		_was_authority = bool(_auth.is_authority)
	_scene = get_tree().current_scene if is_inside_tree() else null


## Authority-guarded. `reason`: impact|special|compactor|barrels|ko. Returns whether slow-mo started.
func request(reason: StringName, focus_pos: Vector3) -> bool:
	if _auth == null or not _auth.require(&"slow_mo"):
		return false
	var now: float = RealClock.now_ms()
	var ko: bool = reason == KO
	if not ko:
		if _active and _reason == KO:
			return false
		if now < _cooldown_until_ms:
			return false
		_cooldown_until_ms = now + float(Tuning.get_int("slowmo.cooldown_ms"))
	var scale: float = clampf(Tuning.get_float("slowmo.ko_scale" if ko else "slowmo.impact_scale"),
			MIN_SCALE, 1.0)
	var duration_ms: int = maxi(1, Tuning.get_int("slowmo.ko_ms" if ko else "slowmo.impact_ms"))
	_active = true
	_reason = reason
	_scale = scale
	_end_ms = now + float(duration_ms)
	_apply(scale)
	_auth.emit(&"slow_mo_trigger", {"time_scale": scale, "duration_real_ms": duration_ms,
		"focus_pos": focus_pos, "reason": String(reason)})
	return true


## Ends slow-mo now and restores `time_scale = 1.0` (no-op when idle).
func cancel(why: StringName = &"cancel") -> void:
	if not _active:
		return
	_active = false
	var reason: StringName = _reason
	_reason = &""
	Engine.time_scale = 1.0
	if _vignette != null:
		_vignette.clear()
	FlightLog.note(FlightRecorder.Category.VFX, "slow-mo ended reason=%s why=%s" % [reason, why])
	ended.emit(reason)


func is_active() -> bool:
	return _active


## A KO Takedown is running: the match flow waits for it before `round_over` presentation.
func is_takedown_active() -> bool:
	return _active and _reason == KO


func active_reason() -> StringName:
	return _reason


## Snapshot value (`SnapshotState.time_scale_percent`, 1..200).
func current_time_scale_percent() -> int:
	return clampi(roundi(Engine.time_scale * 100.0), 1, 200)


func _physics_process(delta: float) -> void:
	if not get_tree().paused:
		_sim_ms += delta * 1000.0


func _process(_delta: float) -> void:
	_check_exit_paths()
	if not _active:
		return
	var now: float = RealClock.now_ms()
	if now >= _end_ms:
		cancel(&"done")
		return
	var remaining: float = _end_ms - now
	var ease_ms: float = float(Tuning.get_int("slowmo.ease_out_ms"))
	if ease_ms > 0.0 and remaining < ease_ms:
		_apply(lerpf(1.0, _scale, remaining / ease_ms))
	else:
		_apply(_scale)


func _check_exit_paths() -> void:
	var tree: SceneTree = get_tree()
	if _auth != null and is_instance_valid(_auth):
		var mid: String = str(_auth.match_id)
		var auth_now: bool = bool(_auth.is_authority)
		if mid != _match_id or auth_now != _was_authority:
			_match_id = mid
			_was_authority = auth_now
			_burst.clear()
			cancel(&"match_changed")
	if tree.current_scene != _scene:
		_scene = tree.current_scene
		cancel(&"scene_changed")
	if tree.paused:
		cancel(&"paused")


func _apply(scale: float) -> void:
	Engine.time_scale = clampf(scale, MIN_SCALE, 1.0)


func _on_sim_event(kind: StringName, data: Dictionary) -> void:
	match kind:
		&"slow_mo_trigger":
			_present(data)
		&"round_start":
			_burst.clear()
			cancel(&"round_reset")
		&"hit_confirmed":
			if _auth != null and _auth.is_authority:
				_on_hit(data)


func _on_hit(data: Dictionary) -> void:
	var target: int = int(data.get("target", -1))
	var dmg: int = int(data.get("dmg", 0))
	var pos: Vector3 = data.get("pos", Vector3.ZERO) as Vector3
	if int(data.get("hp_after", 1)) <= 0:
		_burst.erase(target)
		request(KO, pos)
		return
	var window_ms: float = float(Tuning.get_int("slowmo.burst_window_ms"))
	var hits: Array = _burst.get(target, [])
	var kept: Array = []
	var total: int = dmg
	for h: Array in hits:
		if _sim_ms - float(h[0]) <= window_ms:
			kept.append(h)
			total += int(h[1])
	kept.append([_sim_ms, dmg])
	_burst[target] = kept
	if total >= Tuning.get_int("slowmo.min_damage") and request(IMPACT, pos):
		_burst.erase(target)


func _present(data: Dictionary) -> void:
	var reason: StringName = StringName(str(data.get("reason", "impact")))
	var focus: Vector3 = data.get("focus_pos", Vector3.ZERO) as Vector3
	var scale: float = float(data.get("time_scale", 1.0))
	var duration_ms: int = int(data.get("duration_real_ms", 0))
	if _vignette != null:
		var strength: float = Tuning.get_float("vfx.slowmo_vignette")
		_vignette.pulse(strength if reason == KO else strength * 0.6, duration_ms)
	HapticsDirector.play(&"ko_rumble" if reason == KO else &"ram_thud")
	started.emit(reason, focus, scale, duration_ms)
