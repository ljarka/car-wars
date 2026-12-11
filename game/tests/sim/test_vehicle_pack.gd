## Vehicle packs loaded from disk and driven (T-027a, ADR 0023): a Kenney-style `.glb` on a
## Bruiser base with its own physics, a wheel-less box model (fallbacks), and the `packs.*` limits.
extends TestCase

const SPAWN: Vector3 = Vector3(0.0, 1.2, 0.0)

var _world: Node3D


func before_each() -> void:
	tick_budget = 900
	PackFixture.cleanup()
	_world = Node3D.new()
	add_child(_world)
	ChassisFixture.build_ground(_world)


func after_each() -> void:
	PackFixture.cleanup()
	Tuning.set_value("packs.max_triangles", Tuning.config.default_value("packs.max_triangles"))
	Tuning.set_value("packs.max_materials", Tuning.config.default_value("packs.max_materials"))
	_world.queue_free()
	await await_process_frames(1)


func _heavy_long_physics() -> Dictionary:
	var physics: Dictionary = PackFixture.base_physics(VehicleRegistry.BRUISER)
	physics["mass_kg"] = 2400.0
	physics["half_length_m"] = 2.0
	return physics


func _spawn(vid: String) -> ChassisPhysics:
	var car: ChassisPhysics = VehicleRegistry.instantiate(vid, 0)
	car.position = SPAWN
	_world.add_child(car)
	return car


func test_pack_loads_and_drives_with_its_own_physics() -> void:
	var dir: String = PackFixture.install("buggy", VehicleRegistry.BRUISER, PackFixture.KENNEY_GLB,
			_heavy_long_physics())
	assert_eq(PackLoader.scan(PackFixture.ROOT), {"buggy": PackedStringArray()}, "scan loads it")
	assert_eq(VehicleRegistry.pack_dir("pack.buggy"), dir, "pack dir")
	var car: ChassisPhysics = _spawn("pack.buggy")
	await await_physics_frames(60)
	assert_eq(car.vehicle_id, "pack.buggy", "vehicle id")
	assert_eq(car.mass, 2400.0, "pack mass")
	var shape: BoxShape3D = (car.get_node("BodyShape") as CollisionShape3D).shape as BoxShape3D
	assert_near(shape.size.z, 4.0, 0.001, "collider from pack half_length_m")
	var model: Node3D = car.get_node("Visual/Model") as Node3D
	var length: float = PackVisualFit.model_aabb(model).size.z * model.scale.z
	assert_near(length, 4.0, 0.05, "model scaled to the pack length")
	assert_true(model.find_child("wheel-front-left", true, false) != null, "own wheels kept")
	assert_true(model.find_child("builtin_mg", true, false) != null, "base MG attached")
	var hood: Marker3D = car.get_node("HoodMount") as Marker3D
	assert_true(hood.position.z < -1.0, "hood mount moved forward with the longer body (%s)" % hood.position)
	assert_eq(car.grounded_corners(), 4, "rests on four corners")
	var start: Vector3 = car.global_position
	for i: int in 180:
		ChassisFixture.drive(car, 1.0)
		await await_physics_frames(1)
	assert_true(car.forward_speed() > 8.0, "drives forward (%.1f m/s)" % car.forward_speed())
	assert_true(car.global_position.distance_to(start) > 10.0, "covers ground")


func test_wheelless_model_uses_fallbacks() -> void:
	PackFixture.install("brick", VehicleRegistry.VIPER, "box:", PackFixture.base_physics(VehicleRegistry.VIPER))
	assert_eq(PackLoader.load_pack(PackFixture.ROOT.path_join("brick")), PackedStringArray(), "loads")
	var car: ChassisPhysics = _spawn("pack.brick")
	await await_physics_frames(30)
	var visual: Node3D = car.get_node("Visual") as Node3D
	visual.call(&"apply_damage_stage", 3)
	var hull: GeometryInstance3D = car.find_child("hull", true, false) as GeometryInstance3D
	assert_true(hull != null and hull.material_overlay != null, "wear overlay on a model without body")
	visual.call(&"apply_damage_stage", 0)
	assert_true(hull.material_overlay == null, "clean again")
	assert_true(car.find_child("ReverseLightL", true, false) != null, "box reverse lenses without reverse_light")
	for i: int in 60:
		ChassisFixture.drive(car, 1.0)
		await await_physics_frames(1)
	assert_true(car.forward_speed() > 3.0, "drives without wheel nodes")


func test_model_reverse_light_material_replaces_box_lenses() -> void:
	PackFixture.install("lamp", VehicleRegistry.VIPER, "lamp:", PackFixture.base_physics(VehicleRegistry.VIPER))
	assert_eq(PackLoader.load_pack(PackFixture.ROOT.path_join("lamp")), PackedStringArray(), "loads")
	var car: ChassisPhysics = _spawn("pack.lamp")
	await await_physics_frames(30)
	assert_true(car.find_child("ReverseLightL", true, false) == null, "no box lenses (T-030)")
	var body: MeshInstance3D = car.find_child("body", true, false) as MeshInstance3D
	var glass: BaseMaterial3D = body.get_surface_override_material(0) as BaseMaterial3D
	assert_true(glass != null and glass.emission_enabled, "model's reverse_light glass is the lamp")
	var off: float = glass.emission_energy_multiplier
	ChassisFixture.drive(car, -1.0, 0.0)
	await await_physics_frames(45)
	assert_true(car.get_node("Visual").get("reversing") as bool, "reversing")
	assert_true(glass.emission_energy_multiplier > off, "glass glows while reversing")


func test_turn_signals_blink_on_the_steered_side() -> void:
	PackFixture.install("blinker", VehicleRegistry.VIPER, "signals:", PackFixture.base_physics(VehicleRegistry.VIPER))
	assert_eq(PackLoader.load_pack(PackFixture.ROOT.path_join("blinker")), PackedStringArray(), "loads")
	var car: ChassisPhysics = _spawn("pack.blinker")
	var lamps: VehicleLampRig = car.get_node("Visual").get("lamps") as VehicleLampRig
	await await_physics_frames(20)
	assert_true(lamps.has_turn_signals(), "model's turn_signal_left / _right found (T-031)")
	var lit: Dictionary = {-1: 0, 1: 0}
	for i: int in 90:
		ChassisFixture.drive(car, 0.6, 1.0)
		await await_physics_frames(1)
		for side: int in [-1, 1]:
			lit[side] = int(lit[side]) + (1 if lamps.turn_lit(side) else 0)
	assert_true(int(lit[1]) > 10 and int(lit[1]) < 80, "right signal blinks while steering right (%s)" % lit)
	assert_eq(int(lit[-1]), 0, "left signal stays dark")
	for i: int in 40:
		ChassisFixture.drive(car, 0.6, 0.0)
		await await_physics_frames(1)
	assert_false(lamps.turn_lit(1) or lamps.turn_lit(-1), "dark when driving straight")
	var body: MeshInstance3D = car.find_child("body", true, false) as MeshInstance3D
	var right: BaseMaterial3D = body.get_surface_override_material(1) as BaseMaterial3D
	assert_eq(right.albedo_color, Color.WHITE, "dark signal shows the model's own glass colour")


func test_limits_and_bad_packs_are_rejected() -> void:
	PackFixture.install("big", VehicleRegistry.BRUISER, PackFixture.KENNEY_GLB,
			PackFixture.base_physics(VehicleRegistry.BRUISER))
	Tuning.set_value("packs.max_triangles", 1000)
	var problems: PackedStringArray = PackLoader.load_pack(PackFixture.ROOT.path_join("big"))
	assert_true(problems.size() == 1 and problems[0].contains("triangles"), "triangle cap: %s" % str(problems))
	assert_false(VehicleRegistry.has("pack.big"), "not registered")
	assert_false(Tuning.config.packs.has("pack.big"), "physics dropped")
	Tuning.set_value("packs.max_triangles", Tuning.config.default_value("packs.max_triangles"))
	PackFixture.install("manymats", VehicleRegistry.BRUISER, PackFixture.KENNEY_GLB,
			PackFixture.base_physics(VehicleRegistry.BRUISER))
	Tuning.set_value("packs.max_materials", 1)
	problems = PackLoader.load_pack(PackFixture.ROOT.path_join("manymats"))
	assert_true(problems.size() == 1 and problems[0].contains("materials"), "material cap (T-041): %s" % str(problems))
	assert_false(VehicleRegistry.has("pack.manymats"), "not registered")
	Tuning.set_value("packs.max_materials", Tuning.config.default_value("packs.max_materials"))
	PackFixture.install("nomodel", VehicleRegistry.BRUISER, "", PackFixture.base_physics(VehicleRegistry.BRUISER))
	assert_false(PackLoader.load_pack(PackFixture.ROOT.path_join("nomodel")).is_empty(), "missing model")
	PackFixture.install("renamed", VehicleRegistry.BRUISER, "box:",
			PackFixture.base_physics(VehicleRegistry.BRUISER), {"id": "other"})
	assert_false(PackLoader.load_pack(PackFixture.ROOT.path_join("renamed")).is_empty(), "id != folder")
	var heavy: Dictionary = PackFixture.base_physics(VehicleRegistry.BRUISER)
	heavy["mass_kg"] = 1.0e9
	PackFixture.install("anvil", VehicleRegistry.BRUISER, "box:", heavy)
	assert_false(PackLoader.load_pack(PackFixture.ROOT.path_join("anvil")).is_empty(), "physics out of range")
