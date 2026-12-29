## T-067 combat feel: who hit whom, camera shake from blasts and hits (+ switch), hit marker and
## damage direction, positioned combat sounds with a KO crack, limiter on the Master bus.
extends TestCase

const HULL: String = "wpn:machine_gun"


func after_each() -> void:
	Authority.is_authority = true
	Engine.time_scale = 1.0
	Tuning.reset_all()
	Tuning.save_now()
	Authority.reset()


func _hit(target: int, source: String, dmg: int = 6, pos: Vector3 = Vector3.ZERO, hp: int = 50) -> Dictionary:
	return {"target": target, "dmg": dmg, "hp_after": hp, "pos": pos, "source": source}


func _shot(slot: int, aim: Vector3) -> Dictionary:
	return {"player_slot": slot, "weapon_id": WeaponRegistry.MACHINE_GUN, "origin": Vector3.ZERO,
		"dir": Vector3.FORWARD, "target_pos": aim, "proj_id": 0}


func test_attribution_duel_and_arena_damage() -> void:
	var who := HitAttribution.new()
	assert_eq(who.attacker(_hit(1, HULL), 2), 0, "duel: the other car")
	assert_eq(who.attacker(_hit(0, "spc:bass_quake"), 2), 1, "duel: Special")
	for source: String in ["ram", "prop:fuel_barrel", "train", "fall", "sudden_death"]:
		assert_eq(who.attacker(_hit(1, source), 2), -1, "%s has no shooter" % source)


func test_attribution_coop_uses_weapon_and_aim() -> void:
	var who := HitAttribution.new()
	assert_eq(who.attacker(_hit(2, HULL), 4), -1, "nobody fired yet")
	who.note(&"weapon_fired", _shot(0, Vector3(10, 0, 0)))
	who.note(&"weapon_fired", _shot(1, Vector3(-10, 0, 0)))
	who.note(&"weapon_fired", _shot(3, Vector3(9, 0, 0)))
	assert_eq(who.attacker(_hit(2, HULL, 6, Vector3(9, 0, 0)), 4), 0, "closest aim, never a teammate")
	assert_eq(who.attacker(_hit(2, HULL, 6, Vector3(-9, 0, 0)), 4), 1, "partner's hit")
	assert_eq(who.attacker(_hit(0, HULL), 4), 3, "bot hits the player")
	who.note(&"round_start", {})
	assert_eq(who.attacker(_hit(2, HULL), 4), -1, "forgotten in a new round")


func test_blast_shake_fades_with_distance_and_can_be_switched_off() -> void:
	assert_near(CombatShake.blast_trauma(0.0, 24.0, 0.8), 0.8, 0.001, "full when close")
	assert_near(CombatShake.blast_trauma(24.0, 24.0, 0.8), 0.0, 0.001, "nothing at the edge")
	var car := Node3D.new()
	add_child(car)
	var cam := ChaseCamera.new()
	cam.target = car
	add_child(cam)
	Authority.local_slot = 0
	var far: Dictionary = {"owner_slot": 1, "proj_id": 1, "type": WeaponRegistry.PROJ_MISSILE, "pos": Vector3(60, 0, 0)}
	Authority.emit(&"projectile_exploded", far)
	assert_eq(cam._trauma, 0.0, "far blast: no shake")
	Authority.emit(&"prop_destroyed", {"prop_id": 0, "kind": "hay_bale", "pos": Vector3.ZERO})
	assert_eq(cam._trauma, 0.0, "a hay bale is no blast")
	Authority.emit(&"hit_confirmed", _hit(1, HULL, 30))
	assert_eq(cam._trauma, 0.0, "hits on others do not shake")
	Authority.emit(&"hit_confirmed", _hit(0, HULL, 30))
	assert_near(cam._trauma, Tuning.get_float("vfx.hit_trauma"), 0.001, "own hit shakes")
	far["pos"] = Vector3(2, 0, 0)
	Authority.emit(&"projectile_exploded", far)
	assert_near(cam._trauma, Tuning.get_float("vfx.explosion_trauma"), 0.001, "strongest counts, no pile-up")
	cam._update_shake(0.01)
	assert_true(cam.camera.position.length() > 0.0, "camera moves")
	Tuning.set_value("camera.shake_enabled", false)
	cam._update_shake(0.01)
	assert_eq(cam.camera.position, Vector3.ZERO, "switch turns every shake off")
	Tuning.set_value("camera.shake_enabled", true)
	cam._trauma = 0.0
	cam.local_slot = 1
	Authority.emit(&"hit_confirmed", _hit(0, HULL, 30))
	assert_eq(cam._trauma, 0.0, "explicit local_slot ignores hits on slot 0")
	Authority.emit(&"hit_confirmed", _hit(1, HULL, 30))
	assert_near(cam._trauma, Tuning.get_float("vfx.hit_trauma"), 0.001, "explicit local_slot shakes on slot 1")
	cam.queue_free()
	car.queue_free()


func test_marker_and_damage_direction() -> void:
	var b := Basis.IDENTITY  # looks along -Z
	assert_near(HitFeedback.screen_angle(b, Vector3.ZERO, Vector3(0, 0, -5)), 0.0, 0.001, "ahead = up")
	assert_near(HitFeedback.screen_angle(b, Vector3.ZERO, Vector3(5, 0, 0)), PI * 0.5, 0.001, "right")
	assert_near(absf(HitFeedback.screen_angle(b, Vector3.ZERO, Vector3(0, 0, 5))), PI, 0.001, "behind = down")
	var cars: Array[ChassisPhysics] = []
	for slot: int in 2:
		var car: ChassisPhysics = VehicleRegistry.instantiate(VehicleRegistry.VIPER, slot)
		add_child(car)
		cars.append(car)
	var cam := Camera3D.new()
	add_child(cam)
	var hits := HitFeedback.new()
	add_child(hits)
	hits.setup(cam, cars, 0)
	assert_eq(hits.mouse_filter, Control.MOUSE_FILTER_IGNORE, "never takes a touch")
	Authority.emit(&"hit_confirmed", _hit(1, HULL))
	assert_true(hits.marker_left_s() > 0.0, "own shot landed: marker")
	assert_eq(hits.threat_count(), 0, "no arc for the enemy's damage")
	Authority.emit(&"hit_confirmed", _hit(0, HULL))
	Authority.emit(&"hit_confirmed", _hit(0, HULL))
	assert_eq(hits.threat_count(), 1, "one arc per attacker")
	Authority.emit(&"hit_confirmed", _hit(0, "ram"))
	assert_eq(hits.threat_count(), 1, "a ram needs no arc")
	Authority.emit(&"hit_confirmed", _hit(0, "prop:fuel_barrel", 20, Vector3(4, 0, 0)))
	assert_eq(hits.threat_count(), 2, "a barrel blast points at the barrel")
	Authority.emit(&"round_start", {"round_index": 1, "spawn_slots": 0})
	assert_eq(hits.threat_count(), 0, "cleared for the next round")
	# Guest (slot 1): the same nodes react to the Host's replicated events.
	var guest := HitFeedback.new()
	add_child(guest)
	guest.setup(cam, cars, 1)
	Authority.begin_match("t067")
	Authority.is_authority = false
	var wire: Dictionary = _hit(1, HULL)
	wire["pos"] = [0.0, 0.0, 0.0]
	Authority.deliver_remote({"match_id": "t067", "event_seq": 1, "sim_tick": 1, "kind": "hit_confirmed", "data": wire})
	assert_eq(guest.threat_count(), 1, "Guest sees where the Host shot from")
	for n: Node in [guest, hits, cam, cars[0], cars[1]]:
		n.queue_free()


func test_combat_voices_place_and_ko_crack() -> void:
	var flat: Array[String] = []
	var v := CombatVoices.new()
	add_child(v)
	v.setup(0, 2, func(path: String, _db: float, _pitch: float) -> void: flat.append(path), true)
	v.hit(_hit(1, HULL))
	assert_true(flat.size() == 1 and AudioCatalog.HIT_TICKS.has(flat[0]), "own hit: metal tick")
	v.hit(_hit(0, HULL))
	assert_true(flat.size() == 2 and AudioCatalog.IMPACT_LIGHT.has(flat[1]), "hit on me: thud, no tick")
	var p: AudioStreamPlayer3D = v.play(AudioCatalog.EXPLOSIONS[0], Vector3(30, 0, 0), -3.0, 1.0)
	assert_eq(p.global_position, Vector3(30, 0, 0), "played where it happened")
	assert_eq(p.max_db, -3.0, "never louder than its own level")
	var last: String = ""
	for _i: int in 12:
		var take: String = v.pick(AudioCatalog.HIT_TICKS)
		assert_true(take != last, "no take twice in a row")
		last = take
	v.hit(_hit(1, HULL, 30, Vector3.ZERO, 0))
	assert_eq(v.kos_played, 1, "KO counted")
	v.step(0.22, false)
	var crack: AudioStreamPlayer = v._ko[AudioCatalog.KO_LAYERS.keys()[0]]
	assert_near(crack.pitch_scale * 0.22, CombatVoices.KO_LAYER_PITCH, 0.001, "crack keeps its pitch in slow-mo")
	assert_eq((v._ko[AudioCatalog.KO_BOOM] as AudioStreamPlayer).pitch_scale, 1.0, "the boom slows down")
	v.stop_all()
	v.queue_free()


func test_master_bus_has_a_limiter() -> void:
	assert_true(AudioServer.get_bus_effect_count(0) > 0
		and AudioServer.get_bus_effect(0, 0) is AudioEffectHardLimiter, "limiter on Master")
