## Pure mix, boost-envelope, chassis-feel & warning-pulse helper for `AudioDirector` (T-025):
## smooth slow-mo music ducking (`audio.slowmo_music_duck_db`), `INCOMING!` alarm/heartbeat
## cadence (`audio.incoming_beep_interval_s`), boost fade envelope, and airborne/water edge triggers.
## Public: `duck_db`, `boost_active`, `incoming_active()`, `set_missile_warning(on)`,
## `trigger_mortar_warning(dur_s)`, `step_music_duck(...)`, `step_incoming(...)`,
## `start_boost(car_boosting)`, `step_boost(...)`, `step_chassis_feel(...)`, `reset()`.
class_name AudioMix
extends RefCounted

const DUCK_SPEED: float = 10.0
const SLOWMO_THRESHOLD: float = 0.99
const BOOST_FADE_OUT_S: float = 0.18
const BOOST_SILENT_DB: float = -40.0
const AIRBORNE_MIN_S: float = 0.22

var duck_db: float = 0.0
var boost_active: bool = false

var _missile_warn: bool = false
var _mortar_warn_left_s: float = 0.0
var _beep_cooldown_s: float = 0.0
var _boost_elapsed_s: float = 0.0
var _boost_seen_flag: bool = false
var _boost_fade_s: float = -1.0
var _airborne_s: float = 0.0
var _was_in_water: bool = false


func reset() -> void:
	duck_db = 0.0
	_missile_warn = false
	_mortar_warn_left_s = 0.0
	_beep_cooldown_s = 0.0


func reset_chassis(in_water_now: bool) -> void:
	_airborne_s = 0.0
	_was_in_water = in_water_now


func set_missile_warning(active: bool) -> void:
	if active and not _missile_warn and _mortar_warn_left_s <= 0.0:
		_beep_cooldown_s = 0.0
	_missile_warn = active


func trigger_mortar_warning(duration_s: float) -> void:
	if _mortar_warn_left_s <= 0.0 and not _missile_warn:
		_beep_cooldown_s = 0.0
	_mortar_warn_left_s = maxf(_mortar_warn_left_s, duration_s)


func incoming_active() -> bool:
	return _missile_warn or _mortar_warn_left_s > 0.0


func step_music_duck(real_dt: float, time_scale: float, target_duck_db: float) -> float:
	var target: float = target_duck_db if time_scale < SLOWMO_THRESHOLD else 0.0
	duck_db = lerpf(duck_db, target, clampf(real_dt * DUCK_SPEED, 0.0, 1.0))
	if absf(duck_db - target) < 0.05:
		duck_db = target
	return duck_db


func step_incoming(real_dt: float, interval_s: float) -> bool:
	if _mortar_warn_left_s > 0.0:
		_mortar_warn_left_s = maxf(0.0, _mortar_warn_left_s - real_dt)
	if not incoming_active():
		_beep_cooldown_s = 0.0
		return false
	_beep_cooldown_s -= real_dt
	if _beep_cooldown_s <= 0.0:
		_beep_cooldown_s = maxf(0.15, interval_s)
		return true
	return false


func start_boost(car_boosting: bool) -> void:
	boost_active = true
	_boost_elapsed_s = 0.0
	_boost_seen_flag = car_boosting
	_boost_fade_s = -1.0


## Returns `{"volume_db": float, "stop": bool}` while `boost_active` is true.
func step_boost(delta: float, car_boosting: bool, duration_s: float, base_db: float) -> Dictionary:
	_boost_elapsed_s += delta
	if car_boosting:
		_boost_seen_flag = true
	if _boost_fade_s < 0.0 and ((_boost_seen_flag and not car_boosting) or _boost_elapsed_s >= duration_s):
		_boost_fade_s = 0.0
	if _boost_fade_s < 0.0:
		return {"volume_db": base_db, "stop": false}
	_boost_fade_s += delta
	var t: float = clampf(_boost_fade_s / BOOST_FADE_OUT_S, 0.0, 1.0)
	if t >= 1.0:
		boost_active = false
		_boost_fade_s = -1.0
		return {"volume_db": BOOST_SILENT_DB, "stop": true}
	return {"volume_db": lerpf(base_db, BOOST_SILENT_DB, t), "stop": false}


## Returns `{"landed": bool, "splashed": bool}` for suspension thud and water splash edges.
func step_chassis_feel(delta: float, grounded: int, wet: bool) -> Dictionary:
	var landed: bool = false
	if grounded == 0:
		_airborne_s += delta
	else:
		landed = _airborne_s >= AIRBORNE_MIN_S and grounded >= 2
		_airborne_s = 0.0
	var splashed: bool = wet and not _was_in_water
	_was_in_water = wet
	return {"landed": landed, "splashed": splashed}
