## Look & juice (T-007c): particle presets, skid-mark ring buffer, ArenaLook palette -> global
## shader uniforms + Low preset, explosion lifecycle, sandbox explosion hook.
extends TestCase

const PALETTE: String = "res://assets/look/sandbox_palette.tres"
const LOW_SUN: String = "res://assets/look/sandbox_palette_low_sun.tres"
const ENV: String = "res://assets/look/world_environment_base.tres"
## Wheel travel per tick slightly above one segment (exact multiples sit on the float edge).
const STEP: float = 1.05


func after_each() -> void:
	var tuning: Node = get_node("/root/Tuning")
	tuning.call("reset_all")
	tuning.call("save_now")


func test_particle_presets_build_properties_and_ramp() -> void:
	var m: ParticleProcessMaterial = ParticlePresets.build({"spread": 12.0, "scale_min": 0.5,
		"ramp": [[0.0, Color(1, 0, 0, 0)], [1.0, Color(0, 0, 1, 1)]]})
	assert_eq(m.spread, 12.0, "spread")
	assert_eq(m.scale_min, 0.5, "scale_min")
	var ramp: GradientTexture1D = m.color_ramp as GradientTexture1D
	assert_true(ramp != null, "ramp texture built")
	assert_eq(ramp.gradient.get_point_count(), 2, "two ramp points")


func test_skid_marks_lay_segments_and_respect_capacity() -> void:
	var skids: SkidMarks = SkidMarks.new()
	add_child(skids)
	skids.track(0, Vector3.ZERO, true)  # first point only anchors
	assert_eq(skids.segment_count(), 0, "anchor, no segment yet")
	for i: int in 10:
		skids.track(0, Vector3(0, 0, -(i + 1) * SkidMarks.SEGMENT_M * STEP), true)
	assert_eq(skids.segment_count(), 10, "one segment per SEGMENT_M")
	skids.track(0, Vector3(0, 0, -100), false)
	skids.track(0, Vector3(0, 0, -200), true)  # re-anchors after a gap, no streak across it
	assert_eq(skids.segment_count(), 10, "no segment across the gap")
	Tuning.set_value("vfx.low_quality", true)
	for i: int in SkidMarks.MAX_SEGMENTS:
		skids.track(1, Vector3(5, 0, -(i + 1) * SkidMarks.SEGMENT_M * STEP), true)
	assert_eq(skids.segment_count(), SkidMarks.MAX_SEGMENTS / 2, "Low preset caps the buffer")
	skids.queue_free()


func test_arena_look_sets_palette_globals_and_low_preset() -> void:
	var look: ArenaLook = ArenaLook.new()
	look.base_environment = load(ENV)
	look.palette = load(PALETTE)
	add_child(look)
	var low_sun: LookPalette = load(LOW_SUN)
	look.apply(low_sun)
	assert_eq(look.globals[&"look_accent"], low_sun.accent, "accent global (dummy renderer cannot read it back)")
	assert_eq(look.sun.light_color, low_sun.sun_color, "sun colour")
	assert_near(look.sun.rotation_degrees.x, -low_sun.sun_elevation_deg, 0.001, "sun elevation")
	assert_true(look.sun.shadow_enabled, "shadows on by default")
	assert_true(look.sun.directional_shadow_split_1 >= 0.25, "split 1 clears the chase car + shadow")
	assert_true(look.sun.directional_shadow_blend_splits, "cascade split blending enabled")
	assert_true(look.environment != load(ENV), "base environment is duplicated, not mutated")
	Tuning.set_value("vfx.sun_shadows", false)
	assert_false(look.sun.shadow_enabled, "shadows off")
	assert_true(look.environment.glow_enabled, "glow is a switch of its own")
	Tuning.set_value("vfx.glow", false)
	assert_false(look.environment.glow_enabled, "glow off")
	look.queue_free()


## T-038: every arena palette paints a horizon panorama in the sky shader (no extra geometry);
## a palette without one keeps the plain gradient.
func test_sky_shader_paints_each_arena_panorama() -> void:
	var look: ArenaLook = ArenaLook.new()
	look.base_environment = load(ENV)
	look.palette = load(PALETTE)
	add_child(look)
	assert_true(look.environment.sky.sky_material == look.sky_material, "sky uses look_sky.gdshader")
	for path: String in ["farm", "rooftop", "sandbox", "scrapyard", "warsaw"]:
		var pal: LookPalette = load("res://assets/look/%s_palette.tres" % path)
		look.apply(pal)
		assert_true(pal.skyline != null, path + " has a panorama")
		assert_true(bool(look.sky_material.get_shader_parameter(&"skyline_enabled")), path + " panorama on")
		assert_eq(look.sky_material.get_shader_parameter(&"sky_top_color"), pal.sky_top, path + " sky colour")
	var plain: LookPalette = (load(PALETTE) as LookPalette).duplicate() as LookPalette
	plain.skyline = null
	look.apply(plain)
	assert_false(bool(look.sky_material.get_shader_parameter(&"skyline_enabled")), "no panorama -> plain sky")
	look.queue_free()


## T-040: a palette with clouds turns the cloud layer on, and it drifts through the
## `look_cloud_offset` global (not the sky shader's TIME), wrapped to 0..1.
func test_cloud_layer_drifts_through_a_global() -> void:
	var look: ArenaLook = ArenaLook.new()
	look.base_environment = load(ENV)
	look.palette = load("res://assets/look/warsaw_palette.tres")
	add_child(look)
	assert_true(look.palette.clouds != null, "warsaw has clouds")
	assert_true(bool(look.sky_material.get_shader_parameter(&"clouds_enabled")), "cloud layer on")
	assert_false((look.sky_material.shader as Shader).code.contains("TIME"), "no TIME in the sky")
	look.cloud_offset = Vector2(0.999, 0.5)
	look._process(1.0)
	assert_true(look.cloud_offset.x < 0.999 and look.cloud_offset.x >= 0.0, "drift wraps at 1")
	var clear: LookPalette = (look.palette as LookPalette).duplicate() as LookPalette
	clear.clouds = null
	look.apply(clear)
	assert_false(bool(look.sky_material.get_shader_parameter(&"clouds_enabled")), "no clouds -> clear sky")
	look.queue_free()


## T-064: ground reads one detail axis and the arena picks the picture; thinner haze at car height.
func test_ground_detail_follows_the_arena_palette() -> void:
	for id: String in ["ground", "grass", "concrete"]:
		var mat: ShaderMaterial = load(LayoutSchema.MATERIALS[id]) as ShaderMaterial
		assert_eq(mat.shader.resource_path, "res://assets/look/ground_surface.gdshader", "%s shader" % id)
		assert_true(mat.get_shader_parameter(&"detail") is Texture2D, "%s has close-up detail" % id)
	for pal_name: String in ["sandbox", "farm", "scrapyard", "rooftop", "frost", "island", "warsaw", "funfair"]:
		var pal: LookPalette = load("res://assets/look/%s_palette.tres" % pal_name) as LookPalette
		var w: Vector3 = pal.ground_detail
		assert_near(w.x + w.y + w.z, 1.0, 0.001, "%s: weights add up to 1" % pal_name)
	var look: ArenaLook = ArenaLook.new()
	look.base_environment = load(ENV)
	look.palette = load("res://assets/look/farm_palette.tres")
	add_child(look)
	assert_true((look.globals[&"look_ground_detail"] as Vector3).y > 0.5, "farm ground is grass")
	look.queue_free()


## T-038: phones draw shadows in one cascade over 55 m (each caster once); desktop keeps two.
func test_mobile_shadows_use_one_short_cascade() -> void:
	OS.set_environment("CARWARS_MOBILE_SHADOWS", "1")
	var look: ArenaLook = ArenaLook.new()
	look.base_environment = load(ENV)
	look.palette = load(PALETTE)
	add_child(look)
	assert_eq(look.sun.directional_shadow_mode, DirectionalLight3D.SHADOW_ORTHOGONAL, "one cascade")
	assert_near(look.sun.directional_shadow_max_distance, ArenaLook.MOBILE_SHADOW_DISTANCE_M, 0.01, "short reach")
	look.queue_free()
	OS.unset_environment("CARWARS_MOBILE_SHADOWS")
	var desk: ArenaLook = ArenaLook.new()
	desk.base_environment = load(ENV)
	desk.palette = load(PALETTE)
	add_child(desk)
	assert_eq(desk.sun.directional_shadow_mode, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, "desktop: two cascades")
	desk.queue_free()


func test_explosion_plays_and_frees_itself() -> void:
	tick_budget = 900
	var boom: Explosion = (load(Explosion.SCENE) as PackedScene).instantiate()
	add_child(boom)
	var done: Dictionary = {"finished": false}
	boom.finished.connect(func() -> void: done["finished"] = true)
	boom.play()
	await await_process_frames(2)
	assert_true(boom.get_node("Fireball").get("emitting") as bool, "fireball emitting")
	assert_true(boom.get_node("FlashLight").get("light_energy") as float > 0.0, "flash light on")
	assert_true((boom.get_node("FlashLight") as Node3D).visible, "flash light visible during flash")
	await await_process_frames(30)
	assert_false((boom.get_node("FlashLight") as Node3D).visible, "flash light hidden after flash fades")
	while not done["finished"]:
		await get_tree().process_frame
	await await_process_frames(1)
	assert_false(is_instance_valid(boom), "explosion freed itself after the scorch faded")


func test_explosion_pool_caps_active_flash_lights_to_one() -> void:
	var pool: ExplosionPool = ExplosionPool.new()
	add_child(pool)
	pool.setup(3)
	var e1: Explosion = pool.spawn(Vector3.ZERO)
	var e2: Explosion = pool.spawn(Vector3(2.0, 0.0, 0.0))
	var e3: Explosion = pool.spawn(Vector3(-2.0, 0.0, 0.0))
	assert_false((e1.get_node("FlashLight") as Node3D).visible, "older blast light muted")
	assert_false((e2.get_node("FlashLight") as Node3D).visible, "second blast light muted")
	assert_true((e3.get_node("FlashLight") as Node3D).visible, "newest blast keeps the single light")
	pool.queue_free()


func test_sandbox_explosion_hook() -> void:
	var sandbox: Sandbox = (load("res://arenas/sandbox/sandbox.tscn") as PackedScene).instantiate()
	add_child(sandbox)
	await await_physics_frames(2)
	assert_true(Tuning.sandbox_actions().has("explode_barrel"), "sandbox bar action registered")
	var boom: Explosion = sandbox.explode_ahead()
	assert_true(boom.is_inside_tree(), "explosion spawned")
	var car: ChassisPhysics = sandbox.get_car(Sandbox.PLAYER_SLOT)
	assert_near(boom.global_position.distance_to(Vector3(car.global_position.x, 0.0,
		car.global_position.z)), 11.0, 0.5, "ahead of the player car")
	sandbox.queue_free()
	await await_process_frames(1)
	assert_false(Tuning.sandbox_actions().has("explode_barrel"), "unregistered with the sandbox")


## Pickup base discs on road strips z-fought when both sat at 0.04 m (owner report, T-046).
func test_road_strips_stay_below_pickup_base_disc() -> void:
	var top_strip: float = minf(ArenaDecor.ROAD_LIFT_M + 13.0 * ArenaDecor.ROAD_STEP_M, ArenaDecor.ROAD_MAX_M)
	assert_true(PickupPad.BASE_HEIGHT_M - top_strip >= 0.015, "pad disc clear of the highest road")
	assert_true(ArenaDecor.ROAD_MAX_M + 0.015 <= PickupPad.BASE_HEIGHT_M, "road cap below the disc")
	assert_true(0.08 - PickupPad.BASE_HEIGHT_M >= 0.02, "disc clear below crate_pad top (0.08 m)")


## Rooftop radar dish sweeps in place about its own centre (owner: it orbited the roof, T-046).
func test_radar_dish_sweeps_about_its_own_centre() -> void:
	var pivot := Vector3(0.1, 0.0, -1.06)
	for k: int in 20:
		var xf: Transform3D = SceneryAnimator.radar_sweep(pivot, float(k) / 20.0)
		assert_true((xf * pivot).distance_to(pivot) < 0.0001, "pivot stays put")
		var yaw: float = absf(xf.basis.get_euler().y)
		assert_true(yaw <= SceneryAnimator.RADAR_SWEEP_RAD + 0.001, "sweep bounded")
	var mid: float = SceneryAnimator.radar_sweep(pivot, 0.5).basis.get_euler().y
	assert_near(mid, SceneryAnimator.RADAR_SWEEP_RAD, 0.001, "reaches the far end")
