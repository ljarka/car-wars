## Tests `arena:education_town` (T-055): `missions_only` registry flag (excluded from battle
## Arena Select), 300 x 300 m `LayoutSchema.validate` contract, all 6 zone node groups built,
## and a 3 s car drive from spawn 0 on solid ground.
extends TestCase

const EXPECTED_ZONES: PackedStringArray = [
	"NumberIslands", "NumberedRooftops", "NumberSkittles",
	"AnswerDrawbridge", "CoinStreet", "PaintWorkshop",
]


func test_layout_validates_and_is_missions_only() -> void:
	assert_true(ArenaRegistry.has(ArenaRegistry.EDUCATION_TOWN), "education_town is registered")
	assert_true(ArenaRegistry.is_missions_only(ArenaRegistry.EDUCATION_TOWN), "flagged missions_only")
	assert_false(ArenaRegistry.ids().has(ArenaRegistry.EDUCATION_TOWN), "excluded from battle ArenaRegistry.ids()")
	assert_true(ArenaRegistry.all_ids().has(ArenaRegistry.EDUCATION_TOWN), "included in all_ids()")
	var layout: Dictionary = ArenaRegistry.load_layout(ArenaRegistry.EDUCATION_TOWN)
	var errs: PackedStringArray = LayoutSchema.validate(layout, true)
	assert_eq(errs.size(), 0, "education_town layout validates cleanly: %s" % str(errs))
	var sz: Array = layout.get("size_m", []) as Array
	assert_eq(float(sz[0]), 300.0, "width is 300 m")
	assert_eq(float(sz[1]), 300.0, "depth is 300 m")
	assert_true(ArenaBuilder.waypoints(layout).is_strongly_connected(), "waypoints strongly connected")
	var oversized_battle: Dictionary = layout.duplicate(true)
	oversized_battle["missions_only"] = false
	var battle_errs: PackedStringArray = LayoutSchema.validate(oversized_battle, true)
	assert_true(battle_errs.size() > 0, "300 m battle arena without missions_only is rejected")


func test_scene_builds_all_six_zones_and_car_drives() -> void:
	var arena: EducationTown = (load(ArenaRegistry.scene_path(ArenaRegistry.EDUCATION_TOWN)) as PackedScene).instantiate() as EducationTown
	add_child(arena)
	assert_true(arena.zones_root != null, "zones_root created")
	for zname: String in EXPECTED_ZONES:
		assert_true(arena.zones_root.get_node_or_null(zname) != null, "zone %s exists" % zname)
	var spawn: Transform3D = ArenaBuilder.spawn_points(arena.layout)[0]
	var car: ChassisPhysics = VehicleRegistry.instantiate(VehicleRegistry.PROTOTYPE, 0)
	car.transform = spawn
	add_child(car)
	var start_pos: Vector3 = car.global_position
	var inp := PlayerInput.new()
	inp.throttle = 1.0
	for _f: int in 180:
		car.set_input(inp)
		await get_tree().physics_frame
	var dist: float = start_pos.distance_to(car.global_position)
	assert_true(dist > 10.0, "car drove > 10 m on Education Town (moved %.1f m)" % dist)
	assert_true(car.global_position.y > 0.1 and car.global_position.y < 3.0,
		"car stayed on solid ground (y=%.2f)" % car.global_position.y)
	car.queue_free()
	arena.queue_free()
