## T-012: `SlowMoDirector` (thresholds, burst, cooldown, KO override, every restore path, real-time
## presentation under slow-mo) and the damage presentation (`DamageVfx` stages + hit flash,
## Total Wreck debris / restore, `ExplosionPool`, `VfxPrewarm`).
extends TestCase

var _auth: Node = null
var _triggers: Array[Dictionary] = []
var _restore: Dictionary = {}
var _world: Node3D = null
var _cars: Array[ChassisPhysics] = []
var _rig: CombatRig = null


func before_each() -> void:
	tick_budget = 900
	_triggers.clear()
	_auth = (load("res://sim/authority.gd") as GDScript).new() as Node
	_auth.name = "TestAuthority"
	add_child(_auth)
	_auth.sim_event.connect(func(kind: StringName, data: Dictionary) -> void:
		if kind == &"slow_mo_trigger":
			_triggers.append(data))
	SlowMoDirector.bind_authority(_auth)


func after_each() -> void:
	SlowMoDirector.cancel(&"test")
	SlowMoDirector.bind_authority(Authority)
	for key: String in _restore:
		Tuning.set_value(key, _restore[key])
	_restore.clear()
	if _rig != null and is_instance_valid(_rig):
		_rig.teardown()
	_rig = null
	if _world != null and is_instance_valid(_world):
		_world.queue_free()
	_world = null
	_cars.clear()
	if _auth != null:
		_auth.queue_free()
		_auth = null
	Authority.reset()


# --- SlowMoDirector -------------------------------------------------------------------------------

func test_heavy_impact_single_hit_and_burst_threshold() -> void:
	_hit(1, 39, 61)
	assert_false(SlowMoDirector.is_active(), "39 dmg < slowmo.min_damage: no slow-mo")
	_hit(1, 5, 56)
	assert_true(SlowMoDirector.is_active(), "39 + 5 in one burst window -> Heavy Impact")
	assert_eq(SlowMoDirector.active_reason(), &"impact")
	assert_near(Engine.time_scale, Tuning.get_float("slowmo.impact_scale"), 1e-4, "impact scale")
	assert_eq(_triggers.size(), 1, "one slow_mo_trigger event")
	assert_eq(str(_triggers[0]["reason"]), "impact")
	assert_eq(int(_triggers[0]["duration_real_ms"]), Tuning.get_int("slowmo.impact_ms"))


func test_burst_window_expires_on_sim_time() -> void:
	_hit(1, 30, 70)
	await await_physics_frames(30)  # 500 ms sim > slowmo.burst_window_ms (300)
	_hit(1, 30, 40)
	assert_false(SlowMoDirector.is_active(), "hits 500 ms apart are not one burst")
	_hit(0, 25, 75)
	assert_false(SlowMoDirector.is_active(), "bursts are per target car")


func test_impact_ends_on_real_time_and_cooldown() -> void:
	_tune("slowmo.cooldown_ms", 1000)
	assert_true(SlowMoDirector.request(&"impact", Vector3.ZERO), "first impact")
	await await_process_frames(roundi(Tuning.get_int("slowmo.impact_ms") / (1000.0 / 60.0)) + 2)
	assert_false(SlowMoDirector.is_active(), "impact over after slowmo.impact_ms real")
	assert_eq(Engine.time_scale, 1.0, "restored to exactly 1.0")
	assert_false(SlowMoDirector.request(&"impact", Vector3.ZERO), "inside the cooldown: refused")
	await await_process_frames(30)  # past 1000 ms since the first trigger
	assert_true(SlowMoDirector.request(&"impact", Vector3.ZERO), "after the cooldown: allowed")


func test_ko_overrides_impact_ignores_cooldown_and_is_never_cut_short() -> void:
	assert_true(SlowMoDirector.request(&"impact", Vector3.ZERO))
	_hit(1, 20, 0, Vector3(3.0, 0.0, 4.0))
	assert_eq(SlowMoDirector.active_reason(), &"ko", "KO overrides a running Heavy Impact")
	assert_true(SlowMoDirector.is_takedown_active())
	assert_near(Engine.time_scale, Tuning.get_float("slowmo.ko_scale"), 1e-4, "KO scale")
	assert_eq(_triggers.back()["focus_pos"], Vector3(3.0, 0.0, 4.0), "focus on the hit point")
	assert_false(SlowMoDirector.request(&"impact", Vector3.ZERO), "an impact never shortens a KO")
	var min_scale: float = 1.0
	var frames: int = roundi(Tuning.get_int("slowmo.ko_ms") / (1000.0 / 60.0)) + 2
	for _i: int in frames:
		await await_process_frames(1)
		min_scale = minf(min_scale, Engine.time_scale)
	assert_true(min_scale > 0.0, "time_scale never 0 (min %.3f)" % min_scale)
	assert_false(SlowMoDirector.is_active(), "KO over after slowmo.ko_ms real")
	assert_eq(Engine.time_scale, 1.0)
	_hit(0, 10, 0)
	assert_eq(SlowMoDirector.active_reason(), &"ko", "a second KO ignores the cooldown")


func test_eases_back_to_one_at_the_end() -> void:
	assert_true(SlowMoDirector.request(&"ko", Vector3.ZERO))
	var ease_frames: int = roundi(Tuning.get_int("slowmo.ease_out_ms") / (1000.0 / 60.0))
	var total: int = roundi(Tuning.get_int("slowmo.ko_ms") / (1000.0 / 60.0))
	await await_process_frames(total - ease_frames / 2)
	assert_true(Engine.time_scale > Tuning.get_float("slowmo.ko_scale") + 0.05
			and Engine.time_scale < 1.0, "easing out (%.2f)" % Engine.time_scale)


func test_restores_on_pause_match_change_round_reset_and_disconnect() -> void:
	for path: String in ["pause", "new_match", "round_start", "disconnect", "cancel"]:
		assert_true(SlowMoDirector.request(&"ko", Vector3.ZERO), "%s: KO started" % path)
		await await_process_frames(2)
		assert_true(Engine.time_scale < 1.0, "%s: slowed" % path)
		match path:
			"pause":
				get_tree().paused = true
			"new_match":
				_auth.begin_match("next-match")
			"round_start":
				_auth.emit(&"round_start", {"round_index": 2, "spawn_slots": 0})
			"disconnect":
				_auth.is_authority = false
			"cancel":
				SlowMoDirector.cancel(&"test")
		await await_process_frames(2)
		assert_false(SlowMoDirector.is_active(), "%s: slow-mo ended" % path)
		assert_eq(Engine.time_scale, 1.0, "%s: time_scale back to 1.0" % path)
		get_tree().paused = false
		_auth.is_authority = true  # reconnect
		await await_process_frames(1)
	assert_true(SlowMoDirector.request(&"ko", Vector3.ZERO), "works again after reconnect")


func test_freeing_the_arena_mid_slow_mo_restores() -> void:
	_build_arena()
	_rig.hulls[1].apply_damage(9999, "test")
	assert_true(SlowMoDirector.is_takedown_active(), "KO on the arena's Authority")
	_world.queue_free()  # CombatRig.teardown via _exit_tree
	_world = null
	_rig = null
	await await_process_frames(1)
	assert_false(SlowMoDirector.is_active())
	assert_eq(Engine.time_scale, 1.0, "arena freed -> 1.0")


func test_freeing_a_director_mid_slow_mo_restores() -> void:
	var d: Node = (load("res://sim/slow_mo_director.gd") as GDScript).new() as Node
	add_child(d)
	d.call("bind_authority", _auth)
	SlowMoDirector.bind_authority(Authority)  # only `d` hears `_auth` now
	assert_true(bool(d.call("request", &"ko", Vector3.ZERO)))
	assert_true(Engine.time_scale < 1.0)
	d.queue_free()
	await await_process_frames(1)
	assert_eq(Engine.time_scale, 1.0, "_exit_tree restored 1.0")


func test_guest_never_decides_and_presents_replicated_triggers() -> void:
	_auth.is_authority = false
	await await_process_frames(1)
	var started: Array[StringName] = []
	var cb: Callable = func(reason: StringName, _p: Vector3, _s: float, _d: int) -> void:
		started.append(reason)
	SlowMoDirector.started.connect(cb)
	TestLog.expect_errors_begin()
	var ok: bool = SlowMoDirector.request(&"ko", Vector3.ZERO)
	TestLog.expect_errors_end(1)
	assert_false(ok, "Guest request refused")
	_auth.emit_signal(&"sim_event", &"hit_confirmed",
			{"target": 1, "dmg": 99, "hp_after": 0, "pos": Vector3.ZERO, "source": "x"})
	assert_false(SlowMoDirector.is_active(), "Guest ignores hits for slow-mo")
	_auth.emit_signal(&"sim_event", &"slow_mo_trigger",
			{"time_scale": 0.22, "duration_real_ms": 1600, "focus_pos": Vector3.ONE, "reason": "ko"})
	SlowMoDirector.started.disconnect(cb)
	assert_eq(started, [&"ko"] as Array[StringName], "replicated trigger presented")
	assert_eq(Engine.time_scale, 1.0, "presentation never touches time_scale on a Guest")


func test_real_time_presentation_ignores_time_scale() -> void:
	assert_true(SlowMoDirector.request(&"ko", Vector3.ZERO))
	var vignette: SlowMoVignette = SlowMoDirector.get_node("Vignette") as SlowMoVignette
	await await_process_frames(8)  # ~133 ms real; at 0.22x that is only ~29 ms of scaled time
	assert_near(vignette.strength(), Tuning.get_float("vfx.slowmo_vignette"), 0.02,
			"vignette faded in on real time")
	var cam := ChaseCamera.new()
	add_child(cam)
	var target := Node3D.new()
	add_child(target)
	cam.target = target
	SlowMoDirector.cancel()
	assert_true(SlowMoDirector.request(&"ko", Vector3(5.0, 0.0, 0.0)))
	await await_process_frames(12)  # 200 ms real > the 150 ms swing-in
	assert_near(cam.focus_blend(), 1.0, 1e-3, "camera swing follows real time")
	cam.queue_free()
	target.queue_free()


# --- Damage presentation --------------------------------------------------------------------------

func test_damage_stages_hit_flash_and_sparks() -> void:
	_build_arena()
	var dv: DamageVfx = _rig.damage_vfx[1]
	var hull: DamageHull = _rig.hulls[1]
	assert_eq(dv.stage, DamageVfx.Stage.CLEAN)
	assert_false(dv.smoke_emitting())
	hull.apply_damage(roundi(hull.max_hp * 0.45), "test")
	assert_eq(dv.stage, DamageVfx.Stage.SMOKING, "<= 60%: grey smoke")
	assert_true(dv.smoke_emitting() and not dv.fire_emitting())
	assert_true(dv.flash_left_ms() > 0.0, "hit flash on")
	assert_true(dv.sparks_fired >= 1, "sparks once damaged")
	await await_process_frames(roundi(Tuning.get_int("vfx.hit_flash_ms") / (1000.0 / 60.0)) + 2)
	assert_eq(dv.flash_left_ms(), 0.0, "flash over after vfx.hit_flash_ms")
	for mi: MeshInstance3D in Wreck.car_meshes(_cars[1]):
		assert_true(mi.material_overlay != null and (mi.material_overlay as StandardMaterial3D).blend_mode != BaseMaterial3D.BLEND_MODE_ADD,
				"flash overlay replaced by stage wear overlay")
	hull.apply_damage(roundi(hull.max_hp * 0.3), "test")
	assert_eq(dv.stage, DamageVfx.Stage.BURNING, "<= 30%: black smoke + flames")
	assert_true(dv.fire_emitting())
	assert_eq(_rig.damage_vfx[0].stage, DamageVfx.Stage.CLEAN, "the other car untouched")


func test_total_wreck_debris_lifetime_and_round_reset() -> void:
	_tune("vfx.debris_lifetime_s", 0.5)
	_build_arena()
	await await_physics_frames(20)
	var wreck: Wreck = _rig.damage_vfx[1].wreck
	_rig.hulls[1].apply_damage(9999, "test")
	assert_eq(_rig.damage_vfx[1].stage, DamageVfx.Stage.WRECKED)
	assert_true(wreck.active, "Total Wreck")
	var n: int = wreck.active_debris()
	assert_true(n >= 4 + Wreck.SCRAP_MIN and n <= 4 + Wreck.SCRAP_MAX, "4 wheels + 3-5 scrap (%d)" % n)
	for b: Node in wreck.find_children("*", "RigidBody3D", false, false):
		var body := b as RigidBody3D
		assert_eq(body.collision_layer, Wreck.DEBRIS_LAYER, "debris layer")
		assert_eq(body.collision_mask, Wreck.WORLD_MASK, "collides with world only")
	assert_true(_rig.explosions.busy_count() >= 1, "pooled KO explosion playing")
	for mi: MeshInstance3D in Wreck.car_meshes(_cars[1]):
		assert_true(mi.material_overlay != null, "chassis blackened")
	assert_true(SlowMoDirector.is_takedown_active(), "KO slow-mo")
	SlowMoDirector.cancel()
	await await_physics_frames(4)
	assert_true(_cars[1].linear_velocity.y > 1.0, "wreck popped up (%.2f m/s)" % _cars[1].linear_velocity.y)
	await await_physics_frames(30)
	assert_eq(wreck.active_debris(), 0, "debris despawned after vfx.debris_lifetime_s")
	_rig.reset_round()
	assert_false(wreck.active, "round reset restores the car")
	assert_eq(_rig.damage_vfx[1].stage, DamageVfx.Stage.CLEAN)
	for mi: MeshInstance3D in Wreck.car_meshes(_cars[1]):
		assert_true(mi.material_overlay == null, "paint back")


func test_explosion_pool_reuses_instances() -> void:
	var pool := ExplosionPool.new()
	add_child(pool)
	pool.setup(2)
	var a: Explosion = pool.spawn(Vector3.ZERO)
	var b: Explosion = pool.spawn(Vector3.ONE)
	assert_true(a != b and pool.size() == 2)
	var c: Explosion = pool.spawn(Vector3.ZERO)
	assert_eq(pool.size(), 3, "grows when all are busy")
	for _i: int in ExplosionPool.MAX_SIZE + 2:
		pool.spawn(Vector3.ZERO)
	assert_eq(pool.size(), ExplosionPool.MAX_SIZE, "capped")
	assert_true(is_instance_valid(c))
	pool.queue_free()


func test_prewarm_draws_everything_then_frees_itself() -> void:
	var warm := VfxPrewarm.new()
	add_child(warm)
	warm.run()
	assert_true(warm.warmed >= 7, "explosion, 4 emitters, char, vignette (%d)" % warm.warmed)
	await await_process_frames(VfxPrewarm.FRAMES + 2)
	assert_false(is_instance_valid(warm), "freed after FRAMES")


func _hit(target: int, dmg: int, hp_after: int, pos: Vector3 = Vector3.ZERO) -> void:
	_auth.emit(&"hit_confirmed", {"target": target, "dmg": dmg, "hp_after": hp_after, "pos": pos,
		"source": "test"})


func _tune(key: String, value: Variant) -> void:
	if not _restore.has(key):
		_restore[key] = Tuning.get_value(key)
	Tuning.set_value(key, value)


## A two-car arena on the global `Authority` (the wreck pop needs authority).
func _build_arena() -> void:
	SlowMoDirector.bind_authority(Authority)
	Authority.reset()
	_world = Node3D.new()
	add_child(_world)
	ChassisFixture.build_ground(_world, 200.0)
	_cars = [
		ChassisFixture.spawn_car(_world, Vector3(0.0, 1.0, 12.0), 0.0),
		ChassisFixture.spawn_car(_world, Vector3(0.0, 1.0, -8.0), 180.0),
	]
	_rig = CombatRig.new()
	_world.add_child(_rig)
	_rig.setup(_cars, [BoostMeter.new(Tuning.config), BoostMeter.new(Tuning.config)], [], 7)
