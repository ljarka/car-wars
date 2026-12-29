## Sounds of Paradise Island (T-060): waves breaking on the beach all around and the two waterfalls
## near the hill. Presentation only; follows `audio.sfx_volume_db`. Public: none.
extends Node

const SURF: String = "res://assets/generated/surf_sfx/surf_loop.wav"
const FALL: String = "res://assets/generated/surf_sfx/waterfall_loop.wav"
const SURF_OFFSET_DB: float = -13.0
const FALL_OFFSET_DB: float = -9.0
const FALL_AT := Vector3(0.0, 1.0, 11.0)
const FALL_REACH_M: float = 42.0

var _surf: AudioStreamPlayer = null
var _falls: Array[AudioStreamPlayer3D] = []


func _ready() -> void:
	_surf = AudioStreamPlayer.new()
	_surf.bus = AudioCatalog.SFX_BUS
	_surf.stream = AudioCatalog.load_stream(SURF, true)
	add_child(_surf)
	for side: float in [1.0, -1.0]:
		var p := AudioStreamPlayer3D.new()
		p.bus = AudioCatalog.SFX_BUS
		p.stream = AudioCatalog.load_stream(FALL, true)
		p.position = FALL_AT * Vector3(1.0, 1.0, side)
		p.unit_size = 7.0
		p.max_distance = FALL_REACH_M
		add_child(p)
		_falls.append(p)
	_apply_volume()
	_surf.play()
	for p: AudioStreamPlayer3D in _falls:
		p.play()
	Tuning.tuning_changed.connect(_on_tuning_changed)


func _exit_tree() -> void:
	if Tuning.tuning_changed.is_connected(_on_tuning_changed):
		Tuning.tuning_changed.disconnect(_on_tuning_changed)
	_surf.stop()
	for p: AudioStreamPlayer3D in _falls:
		p.stop()


func _apply_volume() -> void:
	var db: float = Tuning.get_float("audio.sfx_volume_db")
	_surf.volume_db = db + SURF_OFFSET_DB
	for p: AudioStreamPlayer3D in _falls:
		p.volume_db = db + FALL_OFFSET_DB


func _on_tuning_changed(key: String, _value: Variant) -> void:
	if key == "audio.sfx_volume_db":
		_apply_volume()
