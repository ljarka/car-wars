## Minimal audio (T-007a; full mix in T-025): a speed-modulated engine loop for the followed car
## and a boost whoosh on its `boost_activated` sim event. `AudioServer.playback_speed_scale`
## follows `Engine.time_scale` (slow-mo slows sound). Numbers: `audio.*` tuning (live).
## The headless `Dummy` audio driver never mixes (stopped streams are never released), so nothing
## is started there; pitch/volume logic still runs.
## Public: `follow(car, slot)`, `engine_pitch() -> float`.
class_name AudioDirector
extends Node

const ENGINE_LOOP: String = "res://assets/kenney_sci-fi-sounds/spaceEngineLow_000.ogg"
const BOOST_WHOOSH: String = "res://assets/kenney_sci-fi-sounds/thrusterFire_000.ogg"
const SILENT_DRIVER: String = "Dummy"

var _car: ChassisPhysics
var _slot: int = 0
var _engine: AudioStreamPlayer = AudioStreamPlayer.new()
var _boost: AudioStreamPlayer = AudioStreamPlayer.new()
var _audible: bool = AudioServer.get_driver_name() != SILENT_DRIVER


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_engine.stream = load(ENGINE_LOOP)  # looping is set in its .import (loop=true)
	_boost.stream = load(BOOST_WHOOSH)
	add_child(_engine)
	add_child(_boost)
	Authority.sim_event.connect(_on_sim_event)


func _exit_tree() -> void:
	_engine.stop()
	_boost.stop()
	AudioServer.playback_speed_scale = 1.0


## Engine sound follows `car`; boost whoosh plays for events of `slot`.
func follow(car: ChassisPhysics, slot: int) -> void:
	_car = car
	_slot = slot
	if _audible and not _engine.playing:
		_engine.play()


func engine_pitch() -> float:
	if _car == null or not is_instance_valid(_car):
		return Tuning.get_float("audio.engine_pitch_idle")
	var top: float = Tuning.get_float("vehicles.%s.max_speed" % _car.vehicle_id)
	var ratio: float = clampf(absf(_car.forward_speed()) / maxf(top, 0.001), 0.0, 1.0)
	return lerpf(Tuning.get_float("audio.engine_pitch_idle"), Tuning.get_float("audio.engine_pitch_max"),
		ratio)


func _process(_delta: float) -> void:
	AudioServer.playback_speed_scale = Engine.time_scale
	_engine.volume_db = Tuning.get_float("audio.engine_volume_db")
	_engine.pitch_scale = engine_pitch()
	_engine.stream_paused = get_tree().paused


func _on_sim_event(kind: StringName, data: Dictionary) -> void:
	if _audible and kind == &"boost_activated" and data.has("player_slot") \
			and data["player_slot"] is int and int(data["player_slot"]) == _slot:
		_boost.volume_db = Tuning.get_float("audio.boost_volume_db")
		_boost.play()
