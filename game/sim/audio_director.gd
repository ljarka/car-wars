## Game audio director (ElevenLabs SFX + music): per-car seamless engine loops, boost ignition,
## atmospheric 1970s funk-rock arena soundtrack, realistic car body impacts, suspension landing
## thuds, water splashes, per-weapon & per-Special SFX, pickups, guardrails, explosions, and KO
## bass boom. `AudioServer.playback_speed_scale` follows `Engine.time_scale` (slow-mo slows sound).
## The headless `Dummy` driver never mixes, so playback is skipped there while state logic runs.
## Public: `follow(car, slot)`, `engine_pitch() -> float`, `is_boost_active() -> bool`,
## `impacts_played`, `hits_played`, `explosions_played`, `kos_played`.
class_name AudioDirector
extends Node

const HIT_HEAVY_DMG: int = 20
const EXPLOSION_DB: float = -2.0
const KO_DB: float = 2.0
const SILENT_DRIVER: String = "Dummy"
const IMPACT_HEAVY_SPEED_MPS: float = 12.0
const IMPACT_MIN_DB: float = -10.0
const IMPACT_MAX_DB: float = 0.0
const ONESHOT_POOL_SIZE: int = 12

var impacts_played: int = 0
var hits_played: int = 0
var explosions_played: int = 0
var kos_played: int = 0
var incoming_beeps_played: int = 0
var denied_played: int = 0

var _car: ChassisPhysics
var _slot: int = 0
var _engine_vehicle: String = ""
var _music_track: int = -1
var _mix: AudioMix = AudioMix.new()
var _reader_cb: Callable = Callable()
var _engine: AudioStreamPlayer = AudioStreamPlayer.new()
var _boost: AudioStreamPlayer = AudioStreamPlayer.new()
var _music: AudioStreamPlayer = AudioStreamPlayer.new()
var _ko_player: AudioStreamPlayer = AudioStreamPlayer.new()
var _impact_light_players: Array[AudioStreamPlayer] = []
var _impact_heavy_players: Array[AudioStreamPlayer] = []
var _explosion_players: Array[AudioStreamPlayer] = []
var _oneshot_pool: Array[AudioStreamPlayer] = []
var _oneshot_cursor: int = 0
var _streams: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _audible: bool = AudioServer.get_driver_name() != SILENT_DRIVER


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_engine.stream = AudioCatalog.load_stream(AudioCatalog.engine_for("prototype"), true)
	_engine_vehicle = "prototype"
	_boost.stream = AudioCatalog.load_stream(AudioCatalog.BOOST_IGNITE)
	_sync_music_track()
	_ko_player.stream = AudioCatalog.load_stream(AudioCatalog.KO_BOOM)
	for p: AudioStreamPlayer in [_engine, _boost, _music, _ko_player]:
		add_child(p)
	_fill_pool(AudioCatalog.IMPACT_LIGHT, _impact_light_players)
	_fill_pool(AudioCatalog.IMPACT_HEAVY, _impact_heavy_players)
	_fill_pool(AudioCatalog.EXPLOSIONS, _explosion_players)
	for _i: int in ONESHOT_POOL_SIZE:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_oneshot_pool.append(p)
	Authority.sim_event.connect(_on_sim_event)
	_reader_cb = Callable(self, "_read_snapshot")
	Authority.register_snapshot_reader(_reader_cb)


func _exit_tree() -> void:
	if Authority.sim_event.is_connected(_on_sim_event):
		Authority.sim_event.disconnect(_on_sim_event)
	if _reader_cb.is_valid():
		Authority.unregister_snapshot_reader(_reader_cb)
	_disconnect_car()
	for p: AudioStreamPlayer in _all_players():
		p.stop()
	AudioServer.playback_speed_scale = 1.0


## Engine, suspension, water splash and impact sounds follow `car`; boost follows `slot`.
func follow(car: ChassisPhysics, slot: int) -> void:
	_disconnect_car()
	_car = car
	_slot = slot
	_mix.reset_chassis(_car != null and is_instance_valid(_car) and _car.in_water())
	if _car != null and is_instance_valid(_car):
		if not _car.impact_detected.is_connected(_on_impact):
			_car.impact_detected.connect(_on_impact)
		if _car.vehicle_id != _engine_vehicle:
			_engine_vehicle = _car.vehicle_id
			_engine.stop()
			_engine.stream = AudioCatalog.load_stream(AudioCatalog.engine_for(_engine_vehicle), true)
	if _audible:
		if not _engine.playing:
			_engine.play()
		_sync_music_track()


func engine_pitch() -> float:
	if _car == null or not is_instance_valid(_car):
		return Tuning.get_float("audio.engine_pitch_idle")
	var top: float = Tuning.get_float("vehicles.%s.max_speed" % _car.vehicle_id)
	var ratio: float = clampf(absf(_car.forward_speed()) / maxf(top, 0.001), 0.0, 1.0)
	return lerpf(Tuning.get_float("audio.engine_pitch_idle"), Tuning.get_float("audio.engine_pitch_max"),
		ratio)


func is_boost_active() -> bool:
	return _mix.boost_active
func music_duck_db() -> float:
	return _mix.duck_db
func set_incoming_warning(active: bool) -> void:
	_mix.set_missile_warning(active)

func play_countdown_tick(seconds_left: int) -> void:
	if seconds_left > 0:
		_play_oneshot(AudioCatalog.COUNTDOWN_BEEP, -5.5, 0.96 + float(3 - clampi(seconds_left, 1, 3)) * 0.03)
	elif seconds_left == 0:
		_play_oneshot(AudioCatalog.COUNTDOWN_GO, -3.5, 1.0)


func _process(delta: float) -> void:
	AudioServer.playback_speed_scale = Engine.time_scale
	var real_dt: float = delta / maxf(Engine.time_scale, 0.01)
	var paused: bool = get_tree().paused
	_engine.volume_db = Tuning.get_float("audio.engine_volume_db")
	_engine.pitch_scale = engine_pitch()
	_sync_music_track()
	var duck: float = _mix.step_music_duck(real_dt, Engine.time_scale, Tuning.get_float("audio.slowmo_music_duck_db"))
	_music.volume_db = Tuning.get_float("audio.music_volume_db") + duck
	for p: AudioStreamPlayer in _all_players():
		p.stream_paused = paused
	if paused:
		return
	if _mix.step_incoming(real_dt, Tuning.get_float("audio.incoming_beep_interval_s")):
		incoming_beeps_played += 1
		_play_oneshot(AudioCatalog.INCOMING_ALARM, -1.0, 1.0)
		if HapticsDirector != null:
			HapticsDirector.play(&"incoming_heartbeat")
	if _mix.boost_active:
		var res: Dictionary = _mix.step_boost(delta, _car != null and is_instance_valid(_car) and _car.boosting,
			Tuning.get_float("driving.boost_duration_s"), Tuning.get_float("audio.boost_volume_db"))
		_boost.volume_db = float(res["volume_db"])
		if bool(res["stop"]):
			_boost.stop()
	if _car != null and is_instance_valid(_car):
		var feel: Dictionary = _mix.step_chassis_feel(delta, _car.grounded_corners(), _car.in_water())
		if bool(feel["landed"]):
			_play_oneshot(AudioCatalog.SUSPENSION[_rng.randi_range(0, AudioCatalog.SUSPENSION.size() - 1)],
				-3.0, _rng.randf_range(0.92, 1.08))
		if bool(feel["splashed"]):
			_play_oneshot(AudioCatalog.WATER_SPLASH, -2.0, _rng.randf_range(0.94, 1.06))


func _on_sim_event(kind: StringName, data: Dictionary) -> void:
	match kind:
		&"hit_confirmed", &"prop_hit":
			_on_hit(data)
		&"projectile_exploded":
			_play_explosion(EXPLOSION_DB - 4.0)
		&"weapon_fired":
			var wid: int = int(data.get("weapon_id", 0))
			var db: float = -3.0 if wid in [WeaponRegistry.MACHINE_GUN, WeaponRegistry.AUTOCANNON] else -2.0
			_play_oneshot(AudioCatalog.weapon_for(wid), db, _rng.randf_range(0.96, 1.04))
			if wid == WeaponRegistry.SKY_MORTAR and int(data.get("player_slot", -1)) != _slot:
				_mix.trigger_mortar_warning(Tuning.get_float("weapons.sky_mortar_warning_s"))
		&"special_fired":
			_play_oneshot(AudioCatalog.special_for(str(data.get("special", ""))), 1.5, 1.0)
		&"compactor_grab":
			var ph: String = str(data.get("phase", ""))
			if ph == "crush":
				_play_oneshot(AudioCatalog.SPC_COMPACTOR_CRUSH, 1.5, 1.0)
			elif ph == "grab" or ph == "whiff":
				_play_oneshot(AudioCatalog.SPC_COMPACTOR, 1.0, 1.0)
		&"boost_denied", &"special_denied":
			if data.has("player_slot") and data["player_slot"] is int and int(data["player_slot"]) == _slot:
				denied_played += 1
				_play_oneshot(AudioCatalog.UI_DENIED, -5.0, 1.0)
		&"round_start":
			_mix.reset()
		&"pickup_collected":
			_play_oneshot(AudioCatalog.PICKUP_CRATE, -3.0, _rng.randf_range(0.96, 1.05))
		&"prop_destroyed":
			var pkind: String = str(data.get("kind", ""))
			if pkind == "guardrail":
				_play_oneshot(AudioCatalog.GUARDRAIL_BREAK, -1.0, _rng.randf_range(0.92, 1.08))
			elif pkind == "hay_bale":
				_play_oneshot(AudioCatalog.IMPACT_LIGHT[0], -5.0, _rng.randf_range(1.25, 1.42))
			else:
				_play_explosion(EXPLOSION_DB - 1.0)
		&"boost_activated":
			if data.has("player_slot") and data["player_slot"] is int and int(data["player_slot"]) == _slot:
				_mix.start_boost(_car != null and is_instance_valid(_car) and _car.boosting)
				_boost.volume_db = Tuning.get_float("audio.boost_volume_db")
				if _audible:
					_boost.play()


func _on_hit(data: Dictionary) -> void:
	var sfx_db: float = Tuning.get_float("audio.sfx_volume_db")
	if int(data.get("hp_after", 1)) <= 0:
		kos_played += 1
		_ko_player.volume_db = KO_DB + sfx_db
		if _audible:
			_ko_player.play()
		_play_explosion(EXPLOSION_DB)
		return
	if str(data.get("source", "")) == "ram":
		return
	var dmg: int = int(data.get("dmg", 0))
	var pool: Array[AudioStreamPlayer] = _impact_heavy_players if dmg >= HIT_HEAVY_DMG else _impact_light_players
	if pool.is_empty():
		return
	var player: AudioStreamPlayer = pool[_rng.randi_range(0, pool.size() - 1)]
	player.volume_db = lerpf(IMPACT_MIN_DB, IMPACT_MAX_DB, clampf(float(dmg) / 30.0, 0.0, 1.0)) + sfx_db
	player.pitch_scale = _rng.randf_range(0.95, 1.1)
	hits_played += 1
	if _audible:
		player.play()


func _play_explosion(volume_db: float) -> void:
	if _explosion_players.is_empty():
		return
	var player: AudioStreamPlayer = _explosion_players[_rng.randi_range(0, _explosion_players.size() - 1)]
	player.volume_db = volume_db + Tuning.get_float("audio.sfx_volume_db")
	player.pitch_scale = _rng.randf_range(0.9, 1.05)
	explosions_played += 1
	if _audible:
		player.play()


func _on_impact(speed_mps: float) -> void:
	var pool: Array[AudioStreamPlayer] = _impact_heavy_players if speed_mps >= IMPACT_HEAVY_SPEED_MPS else _impact_light_players
	if pool.is_empty():
		return
	var strength: float = clampf((speed_mps - ChassisPhysics.IMPACT_MIN_DV_MPS) / 16.0, 0.0, 1.0)
	var player: AudioStreamPlayer = pool[_rng.randi_range(0, pool.size() - 1)]
	player.volume_db = lerpf(IMPACT_MIN_DB, IMPACT_MAX_DB, strength) + Tuning.get_float("audio.sfx_volume_db")
	player.pitch_scale = _rng.randf_range(0.92, 1.08)
	impacts_played += 1
	if _audible:
		player.play()


func _play_oneshot(path: String, volume_db: float, pitch: float) -> void:
	if path.is_empty() or not _audible or _oneshot_pool.is_empty():
		return
	if not _streams.has(path):
		_streams[path] = AudioCatalog.load_stream(path)
	var stream: AudioStream = _streams[path] as AudioStream
	if stream == null:
		return
	var p: AudioStreamPlayer = _oneshot_pool[_oneshot_cursor % _oneshot_pool.size()]
	_oneshot_cursor += 1
	p.stream = stream
	p.volume_db = volume_db + Tuning.get_float("audio.sfx_volume_db")
	p.pitch_scale = pitch
	p.play()


func _fill_pool(paths: PackedStringArray, out: Array[AudioStreamPlayer]) -> void:
	for path: String in paths:
		var p := AudioStreamPlayer.new()
		p.stream = AudioCatalog.load_stream(path)
		add_child(p)
		out.append(p)


func _all_players() -> Array[AudioStreamPlayer]:
	var all: Array[AudioStreamPlayer] = [_engine, _boost, _music, _ko_player]
	all.append_array(_impact_light_players)
	all.append_array(_impact_heavy_players)
	all.append_array(_explosion_players)
	all.append_array(_oneshot_pool)
	return all


func _sync_music_track() -> void:
	var enabled: bool = Tuning.get_bool("audio.music_enabled")
	var idx: int = posmod(Tuning.get_int("audio.music_track"), AudioCatalog.MUSIC_TRACKS.size())
	if idx != _music_track:
		_music_track = idx
		_music.stop()
		_music.stream = AudioCatalog.load_stream(AudioCatalog.MUSIC_TRACKS[idx], true)
	if not enabled:
		if _music.playing:
			_music.stop()
	elif _audible and _car != null and not _music.playing:
		_music.play()


func _read_snapshot(_playout: SnapshotState, newest: SnapshotState) -> void:
	if newest != null and _slot >= 0 and _slot < newest.cars.size():
		_mix.set_missile_warning(newest.has_flag(_slot, SnapshotState.Flag.MISSILE_LOCKED_WARNING))


func _disconnect_car() -> void:
	if _car != null and is_instance_valid(_car) and _car.impact_detected.is_connected(_on_impact):
		_car.impact_detected.disconnect(_on_impact)
