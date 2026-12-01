## Minimal audio (T-007a; full mix in T-025): a speed-modulated engine loop for the followed car,
## a boost whoosh tied to `boost_duration_s` / `car.boosting` (fades out when boost ends), and
## metallic impact SFX on obstacle / vehicle collisions (`car.impact_detected`).
## `AudioServer.playback_speed_scale` follows `Engine.time_scale` (slow-mo slows sound).
## The headless `Dummy` audio driver never mixes (stopped streams are never released), so nothing
## is started there; pitch/volume/state logic still runs.
## Public: `follow(car, slot)`, `engine_pitch() -> float`, `is_boost_active() -> bool`, `impacts_played`.
class_name AudioDirector
extends Node

const ENGINE_LOOP: String = "res://assets/kenney_sci-fi-sounds/spaceEngineLow_000.ogg"
const BOOST_WHOOSH: String = "res://assets/kenney_sci-fi-sounds/thrusterFire_000.ogg"
const IMPACT_MEDIUM: PackedStringArray = [
	"res://assets/generated/sfx/car_impact_light_0.wav",
	"res://assets/generated/sfx/car_impact_light_1.wav",
	"res://assets/generated/sfx/car_impact_light_2.wav",
]
const IMPACT_HEAVY: PackedStringArray = [
	"res://assets/generated/sfx/car_impact_heavy_0.wav",
	"res://assets/generated/sfx/car_impact_heavy_1.wav",
	"res://assets/generated/sfx/car_impact_heavy_2.wav",
]
const LANDING_THUD: PackedStringArray = [
	"res://assets/generated/sfx/car_landing_0.wav",
	"res://assets/generated/sfx/car_landing_1.wav",
]
const SILENT_DRIVER: String = "Dummy"
const BOOST_FADE_OUT_S: float = 0.18
const BOOST_SILENT_DB: float = -40.0
const IMPACT_HEAVY_SPEED_MPS: float = 12.0
const IMPACT_MIN_DB: float = -10.0
const IMPACT_MAX_DB: float = 0.0

var impacts_played: int = 0
var landings_played: int = 0

var _car: ChassisPhysics
var _slot: int = 0
var _engine: AudioStreamPlayer = AudioStreamPlayer.new()
var _boost: AudioStreamPlayer = AudioStreamPlayer.new()
var _impact: AudioStreamPlayer = AudioStreamPlayer.new()
var _impact_medium_streams: Array[AudioStream] = []
var _impact_heavy_streams: Array[AudioStream] = []
var _landing_streams: Array[AudioStream] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _audible: bool = AudioServer.get_driver_name() != SILENT_DRIVER
var _boost_active: bool = false
var _boost_elapsed_s: float = 0.0
var _boost_seen_flag: bool = false
var _boost_fade_s: float = -1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_engine.stream = load(ENGINE_LOOP)  # looping is set in its .import (loop=true)
	_boost.stream = load(BOOST_WHOOSH)
	for path: String in IMPACT_MEDIUM:
		_impact_medium_streams.append(load(path) as AudioStream)
	for path: String in IMPACT_HEAVY:
		_impact_heavy_streams.append(load(path) as AudioStream)
	for path: String in LANDING_THUD:
		_landing_streams.append(load(path) as AudioStream)
	add_child(_engine)
	add_child(_boost)
	add_child(_impact)
	Authority.sim_event.connect(_on_sim_event)


func _exit_tree() -> void:
	_disconnect_car()
	_engine.stop()
	_boost.stop()
	_impact.stop()
	AudioServer.playback_speed_scale = 1.0


## Engine and impact sounds follow `car`; boost whoosh plays for events of `slot`.
func follow(car: ChassisPhysics, slot: int) -> void:
	_disconnect_car()
	_car = car
	_slot = slot
	if _car != null and is_instance_valid(_car):
		if not _car.impact_detected.is_connected(_on_impact):
			_car.impact_detected.connect(_on_impact)
		if not _car.landed.is_connected(_on_landed):
			_car.landed.connect(_on_landed)
	if _audible and not _engine.playing:
		_engine.play()


func engine_pitch() -> float:
	if _car == null or not is_instance_valid(_car):
		return Tuning.get_float("audio.engine_pitch_idle")
	var top: float = Tuning.get_float("vehicles.%s.max_speed" % _car.vehicle_id)
	var ratio: float = clampf(absf(_car.forward_speed()) / maxf(top, 0.001), 0.0, 1.0)
	return lerpf(Tuning.get_float("audio.engine_pitch_idle"), Tuning.get_float("audio.engine_pitch_max"),
		ratio)


func is_boost_active() -> bool:
	return _boost_active


func _process(delta: float) -> void:
	AudioServer.playback_speed_scale = Engine.time_scale
	var paused: bool = get_tree().paused
	_engine.volume_db = Tuning.get_float("audio.engine_volume_db")
	_engine.pitch_scale = engine_pitch()
	_engine.stream_paused = paused
	_boost.stream_paused = paused
	_impact.stream_paused = paused
	if _boost_active and not paused:
		_update_boost(delta)


func _update_boost(delta: float) -> void:
	_boost_elapsed_s += delta
	var car_boosting: bool = _car != null and is_instance_valid(_car) and _car.boosting
	if car_boosting:
		_boost_seen_flag = true
	var dur: float = Tuning.get_float("driving.boost_duration_s")
	if _boost_fade_s < 0.0 and ((_boost_seen_flag and not car_boosting) or _boost_elapsed_s >= dur):
		_boost_fade_s = 0.0
	if _boost_fade_s >= 0.0:
		_boost_fade_s += delta
		var t: float = clampf(_boost_fade_s / BOOST_FADE_OUT_S, 0.0, 1.0)
		_boost.volume_db = lerpf(Tuning.get_float("audio.boost_volume_db"), BOOST_SILENT_DB, t)
		if t >= 1.0:
			_boost.stop()
			_boost_active = false
			_boost_fade_s = -1.0


func _on_sim_event(kind: StringName, data: Dictionary) -> void:
	if kind == &"boost_activated" and data.has("player_slot") \
			and data["player_slot"] is int and int(data["player_slot"]) == _slot:
		_boost_active = true
		_boost_elapsed_s = 0.0
		_boost_seen_flag = _car != null and is_instance_valid(_car) and _car.boosting
		_boost_fade_s = -1.0
		_boost.volume_db = Tuning.get_float("audio.boost_volume_db")
		if _audible:
			_boost.play()


func _on_impact(speed_mps: float) -> void:
	var pool: Array[AudioStream] = _impact_heavy_streams if speed_mps >= IMPACT_HEAVY_SPEED_MPS else _impact_medium_streams
	if pool.is_empty():
		return
	var strength: float = clampf((speed_mps - ChassisPhysics.IMPACT_MIN_DV_MPS) / 16.0, 0.0, 1.0)
	_impact.stream = pool[_rng.randi_range(0, pool.size() - 1)]
	_impact.volume_db = lerpf(IMPACT_MIN_DB, IMPACT_MAX_DB, strength)
	_impact.pitch_scale = _rng.randf_range(0.92, 1.08)
	impacts_played += 1
	if _audible:
		_impact.play()


func _on_landed(fall_speed_mps: float) -> void:
	if _landing_streams.is_empty():
		return
	var strength: float = clampf((fall_speed_mps - ChassisPhysics.LAND_MIN_FALL_MPS) / 10.0, 0.0, 1.0)
	_impact.stream = _landing_streams[_rng.randi_range(0, _landing_streams.size() - 1)]
	_impact.volume_db = lerpf(-7.0, 2.0, strength)
	_impact.pitch_scale = _rng.randf_range(0.92, 1.06)
	landings_played += 1
	if _audible:
		_impact.play()


func _disconnect_car() -> void:
	if _car != null and is_instance_valid(_car):
		if _car.impact_detected.is_connected(_on_impact):
			_car.impact_detected.disconnect(_on_impact)
		if _car.landed.is_connected(_on_landed):
			_car.landed.disconnect(_on_landed)
