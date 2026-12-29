## Pool of positioned one-shot sounds for `AudioDirector` (T-067): shots, hits and blasts away from
## the own car fade with distance (`audio.near_distance_m`: full volume up to there) and come from
## their side of the screen. The oldest voice is reused when all are busy, so a new blast does not
## cut the tail of the previous one. The listener is the current camera.
## Also decides what a hit, blast and KO sound like: a hit on the own car is a dull thud on the car
## (not positioned), an own shot that lands adds a bright metal tick, a KO adds a crack that phone
## speakers can play. The headless `Dummy` driver only counts (`audible` false).
## Public: `setup(slot, cars, flat, audible)`, `note(kind, data)`, `hit(data)`, `explosion(pos, db)`,
## `play(path, pos, volume_db, pitch) -> AudioStreamPlayer3D`, `step(time_scale, paused)`,
## `stop_all()`, `pick(paths)`, counters `hits_played`, `ticks_played`, `explosions_played`, `kos_played`.
class_name CombatVoices
extends Node3D

const POOL_SIZE: int = 10
const MAX_DISTANCE_M: float = 140.0
## Above every audible frequency = the per-voice distance filter is off (saves phone CPU).
const NO_FILTER_HZ: float = 20500.0
const HEAVY_DMG: int = 20
const HIT_MIN_DB: float = -10.0
const OWN_HIT_DB: float = 4.0
const HIT_TICK_DB: float = 0.0
const KO_DB: float = 2.0
## Heard pitch of the KO crack during slow-mo (1 = as recorded).
const KO_LAYER_PITCH: float = 0.8

var hits_played: int = 0
var ticks_played: int = 0
var explosions_played: int = 0
var kos_played: int = 0

var _slot: int = 0
var _cars: int = Teams.PLAYERS
## `(path: String, volume_db: float, pitch: float) -> void`: a one-shot without a place.
var _flat: Callable = Callable()
var _audible: bool = false
var _who: HitAttribution = HitAttribution.new()
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _last_pick: Dictionary = {}
var _streams: Dictionary = {}
## path -> AudioStreamPlayer: the boom (slows down with the world) and its crack layers (do not).
var _ko: Dictionary = {}
var _voices: Array[AudioStreamPlayer3D] = []
var _next: int = 0


func _ready() -> void:
	for i: int in POOL_SIZE:
		var p := AudioStreamPlayer3D.new()
		p.bus = AudioCatalog.SFX_BUS
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.attenuation_filter_cutoff_hz = NO_FILTER_HZ
		p.max_distance = MAX_DISTANCE_M
		p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(p)
		_voices.append(p)
	for path: String in [AudioCatalog.KO_BOOM] + AudioCatalog.KO_LAYERS.keys():
		var k := AudioStreamPlayer.new()
		k.bus = AudioCatalog.SFX_BUS
		k.stream = _stream(path)
		add_child(k)
		_ko[path] = k
	for path: String in AudioCatalog.EXPLOSIONS + AudioCatalog.IMPACT_LIGHT + AudioCatalog.IMPACT_HEAVY:
		_stream(path)  # loaded before the fight, not at the first blast


func setup(slot: int, cars: int, flat: Callable, audible: bool) -> void:
	_slot = slot
	_cars = cars
	_flat = flat
	_audible = audible


func note(kind: StringName, data: Dictionary) -> void:
	_who.note(kind, data)


func hit(data: Dictionary) -> void:
	if int(data.get("hp_after", 1)) <= 0:
		_play_ko()
		return
	if str(data.get("source", "")) == HitAttribution.RAM:
		return
	hits_played += 1
	var dmg: int = int(data.get("dmg", 0))
	var level: float = lerpf(HIT_MIN_DB, 0.0, clampf(float(dmg) / 30.0, 0.0, 1.0))
	var body: String = pick(AudioCatalog.IMPACT_HEAVY if dmg >= HEAVY_DMG else AudioCatalog.IMPACT_LIGHT)
	if int(data.get("target", -1)) == _slot:
		_flat.call(body, level + OWN_HIT_DB, _rng.randf_range(0.85, 0.95))
		return
	play(body, data.get("pos", Vector3.ZERO) as Vector3, level, _rng.randf_range(0.95, 1.1))
	if _who.attacker(data, _cars) == _slot:
		ticks_played += 1
		_flat.call(pick(AudioCatalog.HIT_TICKS), HIT_TICK_DB, _rng.randf_range(0.96, 1.04))


func explosion(pos: Vector3, volume_db: float) -> void:
	explosions_played += 1
	play(pick(AudioCatalog.EXPLOSIONS), pos, volume_db, _rng.randf_range(0.88, 1.08))


## A random take, never the same one twice in a row.
func pick(paths: PackedStringArray) -> String:
	var i: int = _rng.randi_range(0, paths.size() - 1)
	if paths.size() > 1 and paths[i] == str(_last_pick.get(paths[0], "")):
		i = (i + 1) % paths.size()
	_last_pick[paths[0]] = paths[i]
	return paths[i]


func play(path: String, pos: Vector3, volume_db: float, pitch: float) -> AudioStreamPlayer3D:
	var stream: AudioStream = _stream(path) if _audible and not path.is_empty() else null
	if stream == null:
		return null
	var db: float = volume_db + Tuning.get_float("audio.sfx_volume_db")
	var p: AudioStreamPlayer3D = _pick()
	p.stop()
	p.stream = stream
	p.global_position = pos
	p.unit_size = Tuning.get_float("audio.near_distance_m")
	p.volume_db = db
	p.max_db = db  # never louder than its own level, however close
	p.pitch_scale = pitch
	p.play()
	return p


## Every frame: pause state, and the KO crack stays a crack while the world slows down.
func step(time_scale: float, paused: bool) -> void:
	for p: AudioStreamPlayer3D in _voices:
		p.stream_paused = paused
	for path: String in _ko:
		var k: AudioStreamPlayer = _ko[path]
		k.stream_paused = paused
		if path != AudioCatalog.KO_BOOM:
			k.pitch_scale = KO_LAYER_PITCH / maxf(time_scale, 0.1) if time_scale < 1.0 else 1.0


func stop_all() -> void:
	for p: AudioStreamPlayer3D in _voices:
		p.stop()
	for k: AudioStreamPlayer in _ko.values():
		k.stop()


func _play_ko() -> void:
	kos_played += 1
	explosions_played += 1
	for path: String in _ko:
		var k: AudioStreamPlayer = _ko[path]
		k.volume_db = float(AudioCatalog.KO_LAYERS.get(path, KO_DB)) + Tuning.get_float("audio.sfx_volume_db")
		if _audible:
			k.play()


func _stream(path: String) -> AudioStream:
	if not _streams.has(path):
		_streams[path] = AudioCatalog.load_stream(path)
	return _streams[path] as AudioStream


func _pick() -> AudioStreamPlayer3D:
	for i: int in _voices.size():
		var idx: int = (_next + i) % _voices.size()
		if not _voices[idx].playing:
			_next = idx + 1
			return _voices[idx]
	_next += 1
	return _voices[(_next - 1) % _voices.size()]
