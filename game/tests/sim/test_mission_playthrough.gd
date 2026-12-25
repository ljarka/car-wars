## Every Education Town mission can be passed in order, up to the summary: the car is put where each
## goal wants it, props are knocked down one by one (enough of each kind must exist).
extends TestCase

const PROFILE_PATH: String = "user://test_mission_playthrough_profile.json"

var _scene: MissionScene = null


func before_each() -> void:
	tick_budget = 6000
	_scene = (load("res://missions/mission_scene.tscn") as PackedScene).instantiate() as MissionScene
	_scene.configure(ArenaRegistry.EDUCATION_TOWN, VehicleRegistry.VIPER, ProfileStore.new(PROFILE_PATH))
	add_child(_scene)


func after_each() -> void:
	_scene.queue_free()
	await await_process_frames(2)
	if FileAccess.file_exists(PROFILE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PROFILE_PATH))
	Authority.reset()


func test_all_missions_pass() -> void:
	var d: MissionDirector = _scene.director
	await await_physics_frames(MissionDirector.SETTLE_TICKS + 5)
	for i: int in d.missions.size():
		assert_eq(d.index, i, "mission %d is next" % i)
		var id: String = str(d.missions[i]["id"])
		await _solve(d.goal)
		assert_eq(d.goal.state, MissionGoal.State.PASSED, "%s can be passed" % id)
		if d.phase != MissionDirector.Phase.RESULT:
			return
		d.next()
		await await_physics_frames(5)
	assert_eq(d.phase, MissionDirector.Phase.SUMMARY, "summary after the last mission")


func _solve(g: MissionGoal) -> void:
	match g.kind:
		"pick_zone":
			for z: Dictionary in g.zones:
				if int(z["value"]) == g.target():
					await _visit(z["pos"] as Vector3)
		"knock_count":
			await _knock(str(g.spec["prop_kind"]), g.target())
			_scene.director.press_done()
		"fly_rings":
			if g.spec.has("pickup_pos"):
				await _visit(MissionGoal._vec3(g.spec["pickup_pos"]))
				assert_true(g.has_pickup, "drone crate where the mission says")
			for i: int in g.zones.size():
				await _visit(g.zones[i]["pos"] as Vector3)
				if str(g.spec["id"]) == "et_warp_finale" and i == 0:
					# The Warp Pipe takes over here, throws the car through ring 2 and lets it go.
					for _t: int in 900:
						await await_physics_frames(1)
						if g.count >= 2 and _scene.get_car(0).control_mode != ChassisPhysics.ControlMode.PUPPET:
							break
					assert_eq(g.count, 2, "the pipe leads through ring 2")
		"paint_shop":
			var shop: Vector3 = MissionGoal._vec3(g.spec["shop_pos"])
			await _visit(shop)
			var coins: Array[int] = _coins_for(g, 0, g.price)
			assert_false(coins.is_empty(), "coins can make %d" % g.price)
			for i: int in coins:
				await _visit(g.zones[i]["pos"] as Vector3)
			await _visit(shop)
			_scene.director.pick_color()


func _visit(at: Vector3) -> void:
	_scene.get_car(0).queue_correction(CarState.from_transform(
			Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.6), Vector3.ZERO, Vector3.ZERO), 1.0)
	await await_physics_frames(4)


func _knock(kind: String, count: int) -> void:
	var left: int = count
	if kind == "skittle":
		for pin: Node in get_tree().get_nodes_in_group(&"education_skittles"):
			if left > 0 and not (pin as BowlingPin).knocked:
				(pin as BowlingPin).position += Vector3.UP * (BowlingPin.SHIFT_DIST_M + 1.0)
				left -= 1
		await await_physics_frames(3)
		return
	for prop: Node in _scene.combat.props:
		if left > 0 and str(prop.get("prop_kind")) == kind and not bool(prop.get("destroyed")):
			prop.call("apply_prop_damage", 9999, "test")
			left -= 1
			await await_physics_frames(2)


## Indices of coins worth exactly `sum`, [] when impossible.
func _coins_for(g: MissionGoal, from: int, sum: int) -> Array[int]:
	for i: int in range(from, g.zones.size()):
		var v: int = int(g.zones[i]["value"])
		if v == sum:
			return [i]
		if v < sum:
			var rest: Array[int] = _coins_for(g, i + 1, sum - v)
			if not rest.is_empty():
				rest.append(i)
				return rest
	return []
