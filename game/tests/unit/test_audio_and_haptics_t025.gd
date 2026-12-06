## T-025 unit tests: ElevenLabs SFX loading, slow-mo music ducking & pitch scaling,
## `INCOMING!` alarm + heartbeat, and full Guest-side audio + haptics parity via `deliver_remote`.
extends TestCase


func test_new_elevenlabs_sfx_catalog_loads_cleanly() -> void:
	for path: String in [
		AudioCatalog.INCOMING_ALARM,
		AudioCatalog.SPC_COMPACTOR_CRUSH,
		AudioCatalog.UI_DENIED,
		AudioCatalog.COUNTDOWN_BEEP,
		AudioCatalog.COUNTDOWN_GO,
	]:
		assert_true(AudioCatalog.load_stream(path) != null, "loaded %s" % path)
	var seen_drops: Dictionary = {}
	for vid: String in ["prototype", "crusher", "interceptor", "bruiser", "viper"]:
		var eng: AudioStream = AudioCatalog.load_stream(AudioCatalog.engine_for(vid), true)
		assert_true(eng is AudioStreamWAV and (eng as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD,
			"gapless WAV loop for %s" % vid)
		var drop_path: String = AudioCatalog.garage_drop_for(vid)
		assert_true(AudioCatalog.load_stream(drop_path) != null, "loaded drop for %s" % vid)
		assert_false(seen_drops.has(drop_path), "unique drop SFX for %s" % vid)
		seen_drops[drop_path] = true


func test_audio_mix_slowmo_ducking_and_incoming_pulse() -> void:
	var mix: AudioMix = AudioMix.new()
	assert_eq(mix.duck_db, 0.0, "starts unducked")
	for _i: int in 15:
		mix.step_music_duck(0.05, 0.35, -10.0)
	assert_true(mix.duck_db <= -9.5, "music ducks during slow-mo (got %.2f)" % mix.duck_db)
	for _i: int in 15:
		mix.step_music_duck(0.05, 1.0, -10.0)
	assert_eq(mix.duck_db, 0.0, "music returns to 0 dB after slow-mo")

	mix.set_missile_warning(true)
	assert_true(mix.step_incoming(0.016, 0.42), "first incoming pulse fires immediately")
	assert_false(mix.step_incoming(0.1, 0.42), "respects interval cooldown")
	assert_true(mix.step_incoming(0.35, 0.42), "fires again after interval")
	mix.set_missile_warning(false)
	assert_false(mix.step_incoming(0.5, 0.42), "stops when warning clears")


func test_guest_audio_and_haptics_from_remote_events_and_snapshots() -> void:
	var prev_auth: bool = Authority.is_authority
	var prev_slot: int = Authority.local_slot
	var prev_sink: Callable = HapticsDirector.sink
	var fired: Array[StringName] = []
	HapticsDirector.sink = func(_t: PackedInt32Array, _a: PackedInt32Array) -> void:
		fired.append(HapticsDirector.last_effect)
	HapticsDirector.reset()

	Authority.is_authority = false
	Authority.local_slot = 1
	Authority.begin_match("t025test")

	var ad: AudioDirector = AudioDirector.new()
	add_child(ad)
	ad.follow(null, 1)

	# 1. Slow-mo pitch + music ducking on Guest.
	Engine.time_scale = 0.35
	for _i: int in 10:
		ad._process(0.035)
	assert_true(is_equal_approx(AudioServer.playback_speed_scale, 0.35), "playback_speed_scale follows time_scale")
	assert_true(ad.music_duck_db() < -5.0, "music ducked in slow-mo")
	Engine.time_scale = 1.0
	ad._process(0.016)

	# 2. Guest receives remote events (weapon_fired, boost_denied, compactor_grab crush, KO hit).
	Authority.deliver_remote({"match_id": "t025test", "event_seq": 1, "sim_tick": 10,
		"kind": "weapon_fired", "data": {"player_slot": 1, "weapon_id": WeaponRegistry.AUTOCANNON,
		"origin": [0.0, 0.0, 0.0], "dir": [0.0, 0.0, -1.0], "target_pos": [0.0, 0.0, -10.0], "proj_id": 1}})
	assert_true(fired.has(&"weapon_recoil"), "Guest feels weapon_recoil")

	HapticsDirector.reset()
	Authority.deliver_remote({"match_id": "t025test", "event_seq": 2, "sim_tick": 11,
		"kind": "boost_denied", "data": {"player_slot": 1}})
	assert_eq(ad.denied_played, 1, "Guest plays denied SFX")
	assert_true(fired.has(&"denied_blip"), "Guest feels denied_blip")

	HapticsDirector.reset()
	Authority.deliver_remote({"match_id": "t025test", "event_seq": 3, "sim_tick": 12,
		"kind": "compactor_grab", "data": {"crusher_slot": 0, "victim_slot": 1, "phase": "crush",
		"eject_vel": [0.0, 0.0, 0.0]}})
	assert_true(fired.has(&"compactor_crunch"), "Guest feels compactor_crunch")

	# 3. Snapshot MISSILE_LOCKED_WARNING drives INCOMING! alarm + heartbeat on Guest.
	HapticsDirector.reset()
	var snap: SnapshotState = SnapshotState.new()
	snap.set_flag(1, SnapshotState.Flag.MISSILE_LOCKED_WARNING, true)
	Authority.apply_snapshot(snap, snap)
	ad._process(0.016)
	assert_eq(ad.incoming_beeps_played, 1, "Guest plays INCOMING! alarm from snapshot")
	assert_true(fired.has(&"incoming_heartbeat"), "Guest feels incoming_heartbeat")

	# 4. KO hit_confirmed triggers ko_rumble + KO SFX on Guest.
	HapticsDirector.reset()
	Authority.deliver_remote({"match_id": "t025test", "event_seq": 4, "sim_tick": 13,
		"kind": "hit_confirmed", "data": {"target": 1, "dmg": 100, "hp_after": 0,
		"pos": [0.0, 0.0, 0.0], "source": "homing_missile"}})
	assert_eq(ad.kos_played, 1, "Guest plays KO SFX")
	assert_true(fired.has(&"ko_rumble"), "Guest feels ko_rumble")

	# 5. Remote prop_hit plays metallic hit SFX on Guest.
	var prev_hits: int = ad.hits_played
	Authority.deliver_remote({"match_id": "t025test", "event_seq": 5, "sim_tick": 14,
		"kind": "prop_hit", "data": {"prop_id": 0, "kind": "fuel_barrel", "dmg": 4, "pos": [0.0, 0.7, 0.0]}})
	assert_eq(ad.hits_played, prev_hits + 1, "Guest plays hit SFX on prop_hit")

	ad.queue_free()
	HapticsDirector.reset()
	HapticsDirector.sink = prev_sink
	Authority.is_authority = prev_auth
	Authority.local_slot = prev_slot
	Engine.time_scale = 1.0
	AudioServer.playback_speed_scale = 1.0
