## T-054: every `MissionGoal` kind passes and fails correctly (pure, no physics).
extends TestCase


func _quiz(answer: int) -> MathQuiz:
	var q := MathQuiz.new()
	q.a = answer - 1
	q.b = 1
	q.op = "+"
	q.answer = answer
	q.choices = PackedInt32Array([answer + 1, answer, answer - 1])
	q.correct_index = 1
	return q


func test_knock_exact_then_done_passes() -> void:
	var g: MissionGoal = MissionGoal.create({"kind": "knock_count", "prop_kind": "lamp_post", "max": 6}, _quiz(3))
	for _i: int in 3:
		g.on_prop_destroyed("lamp_post")
	g.on_prop_destroyed("fuel_barrel")
	assert_eq(g.count, 3, "only lamps count")
	assert_eq(g.state, MissionGoal.State.RUNNING, "waits for DONE")
	g.press_done()
	assert_eq(g.state, MissionGoal.State.PASSED, "exact count passes")


func test_knock_too_many_fails_at_once_and_too_few_on_done() -> void:
	var g: MissionGoal = MissionGoal.create({"kind": "knock_count", "max": 6}, _quiz(2))
	for _i: int in 3:
		g.on_prop_destroyed("lamp_post")
	assert_eq(g.state, MissionGoal.State.FAILED, "one too many fails")
	var h: MissionGoal = MissionGoal.create({"kind": "knock_count", "max": 6}, _quiz(4))
	h.on_prop_destroyed("lamp_post")
	h.press_done()
	assert_eq(h.state, MissionGoal.State.FAILED, "too few fails on DONE")
	assert_true(h.needs_done_button(), "knock shows DONE")


func test_gate_lanes() -> void:
	var lane_w: float = Tuning.get_float("match.mission_gate_lane_width_m")
	var spec: Dictionary = {"kind": "pick_zone", "pos": [10.0, 4.4, 20.0], "yaw_deg": 0.0}
	var g: MissionGoal = MissionGoal.create(spec, _quiz(5))
	g.tick(Vector3(10.0, 4.6, 20.0 + 10.0))
	assert_eq(g.state, MissionGoal.State.RUNNING, "outside the gate depth: nothing")
	g.tick(Vector3(10.0 + lane_w, 4.6, 20.0))
	assert_eq(g.picked_value, 4, "right lane (+x) holds choice 2")
	assert_eq(g.state, MissionGoal.State.FAILED, "wrong lane fails")
	var ok: MissionGoal = MissionGoal.create(spec, _quiz(5))
	ok.tick(Vector3(10.2, 4.6, 20.5))
	assert_eq(ok.state, MissionGoal.State.PASSED, "middle lane holds the answer")


func test_gate_rotated_90() -> void:
	var lane_w: float = Tuning.get_float("match.mission_gate_lane_width_m")
	var g: MissionGoal = MissionGoal.create({"kind": "pick_zone", "pos": [0, 0, 0], "yaw_deg": 90.0}, _quiz(5))
	# yaw 90: local +x points to world -z.
	g.tick(Vector3(0.0, 0.2, -lane_w))
	assert_eq(g.picked_value, 4, "rotated lane")


func test_spots_and_height_window() -> void:
	var spec: Dictionary = {"kind": "pick_zone", "spots": [[0, 4.4, -36], [0, 4.4, 0], [0, 4.4, 36]]}
	var g: MissionGoal = MissionGoal.create(spec, _quiz(7))
	g.tick(Vector3(0.0, 30.0, 0.0))
	assert_eq(g.state, MissionGoal.State.RUNNING, "far above the zone: not inside")
	g.tick(Vector3(1.0, 4.6, 0.5))
	assert_eq(g.state, MissionGoal.State.PASSED, "spot with the answer")


func test_reach_and_pickup() -> void:
	var r: MissionGoal = MissionGoal.create({"kind": "reach_zone", "pos": [-18, 8.4, -39], "radius_m": 6.0}, null)
	r.tick(Vector3(-18.0, 4.4, -60.0))
	assert_eq(r.state, MissionGoal.State.RUNNING, "not there yet")
	r.tick(Vector3(-15.0, 8.6, -37.0))
	assert_eq(r.state, MissionGoal.State.PASSED, "reached")
	var p: MissionGoal = MissionGoal.create({"kind": "pickup", "pickup_kind": "drone"}, null)
	p.on_pickup("boost")
	assert_eq(p.state, MissionGoal.State.RUNNING, "other pickup ignored")
	p.on_pickup("drone")
	assert_eq(p.state, MissionGoal.State.PASSED, "drone picked")
	assert_false(MissionGoal.uses_math({"kind": "pickup"}), "pickup has no math")
	assert_true(MissionGoal.uses_math({"kind": "knock_count"}), "knock uses math")


func test_fly_rings_in_order() -> void:
	var spec: Dictionary = {
		"kind": "fly_rings", "pickup_kind": "drone", "ring_radius_m": 6.0,
		"rings": [[30, 30, -58], [10, 25, -58], [-10, 20, -58]],
	}
	var g: MissionGoal = MissionGoal.create(spec, null)
	assert_false(MissionGoal.uses_math(spec), "fly_rings has no math")
	assert_eq(g.target(), 3, "target equals ring count")
	assert_false(g.has_pickup, "starts before pickup")
	g.on_pickup("drone")
	assert_true(g.has_pickup, "drone pickup recorded")
	g.tick(Vector3(10.0, 25.0, -58.0))
	assert_eq(g.count, 0, "skipping ring 1 does not count ring 2")
	g.tick(Vector3(30.0, 30.0, -58.0))
	assert_eq(g.count, 1, "ring 1 counted")
	g.tick(Vector3(10.0, 25.0, -58.0))
	assert_eq(g.count, 2, "ring 2 counted")
	assert_eq(g.state, MissionGoal.State.RUNNING, "still 1 ring left")
	g.tick(Vector3(-10.0, 20.0, -58.0))
	assert_eq(g.count, 3, "ring 3 counted")
	assert_eq(g.state, MissionGoal.State.PASSED, "all rings passed")


func test_paint_shop_three_stages_and_overpay_fails() -> void:
	var spec: Dictionary = {
		"kind": "paint_shop", "shop_pos": [0, 0, 92], "shop_radius_m": 7.5, "price": 7,
		"coins": [
			{"pos": [56, 1.5, 74], "value": 5},
			{"pos": [56, 1.5, 80], "value": 2},
			{"pos": [56, 1.5, 86], "value": 5},
		],
	}
	var g: MissionGoal = MissionGoal.create(spec, null)
	assert_eq(g.stage, MissionGoal.STAGE_VISIT_SHOP, "starts at visit shop")
	g.tick(Vector3(56.0, 0.5, 74.0))
	assert_eq(g.count, 0, "coins ignored before visiting shop")
	g.tick(Vector3(0.0, 0.5, 92.0))
	assert_eq(g.stage, MissionGoal.STAGE_COLLECT_COINS, "advances to collect coins")
	g.tick(Vector3(56.0, 0.5, 74.0))
	assert_eq(g.count, 5, "collected 5 zl")
	g.tick(Vector3(56.0, 0.5, 74.0))
	assert_eq(g.count, 5, "same coin not double-counted")
	g.tick(Vector3(56.0, 0.5, 80.0))
	assert_eq(g.count, 7, "exact 7 zl collected")
	assert_eq(g.stage, MissionGoal.STAGE_RETURN_SHOP, "ready to return to shop")
	g.tick(Vector3(0.0, 0.5, 92.0))
	assert_eq(g.stage, MissionGoal.STAGE_PICK_COLOR, "opens color picker")
	g.pick_color()
	assert_eq(g.state, MissionGoal.State.PASSED, "color picked passes")
	var bad: MissionGoal = MissionGoal.create(spec, null)
	bad.tick(Vector3(0.0, 0.5, 92.0))
	bad.tick(Vector3(56.0, 0.5, 74.0))
	bad.tick(Vector3(56.0, 0.5, 86.0))
	assert_eq(bad.state, MissionGoal.State.FAILED, "overpaying (10 > 7) fails")
