## T-054: `MissionHud` top-bar flow — no modal card between missions; result shows in top bar;
## only the final summary opens a centre card.
extends TestCase


func test_cards_and_buttons() -> void:
	var hud := MissionHud.new()
	add_child(hud)
	await await_process_frames(1)
	var got: Array[String] = []
	hud.back_pressed.connect(func() -> void: got.append("back"))
	hud.show_intro(0, 6, "Jedź 2 + 3")
	assert_false(hud.card_open(), "no modal intro card")
	assert_true((hud.get("_task") as Label).text.contains("Jedź 2 + 3"), "task in top bar")
	var g: MissionGoal = MissionGoal.create({"kind": "knock_count", "max": 6}, MathQuiz.make(1, RandomNumberGenerator.new(), 1, 6))
	hud.show_running(g)
	assert_false(hud.card_open(), "card closed while driving")
	assert_true((hud.get("_done_btn") as Button).visible, "DONE for knock missions")
	g.on_prop_destroyed("lamp_post")
	hud.update_progress(g)
	assert_true((hud.get("_counter") as Label).text.ends_with("1"), "counter")
	hud.show_result({"passed": false, "equation": "2 + 3 = 5", "kind": "knock_count", "count": 4, "can_retry": true})
	assert_false(hud.card_open(), "no modal result card")
	assert_true((hud.get("_task") as Label).text.contains("2 + 3 = 5"), "equation shown in top bar")
	hud.show_summary(10, 18)
	assert_true(hud.card_open(), "summary card opens at the end")
	assert_eq((hud.get("_stars") as Label).text, "★★☆", "average 1.7/3 rounds to 2 stars")
	assert_true((hud.get("_body") as Label).text.contains("1.7 / 3.0"), "shows average out of 3.0")
	hud.get("_primary").emit_signal("pressed")
	assert_eq(got, ["back"], "MENU emits back")
	hud.queue_free()


func test_top_bar_auto_hides_and_toggles_on_click() -> void:
	var hud := MissionHud.new()
	add_child(hud)
	await await_process_frames(1)
	hud.show_intro(4, 7, "Jedź pod wieżowce")
	assert_true((hud.get("_bar") as Control).visible, "bar starts expanded")
	assert_false((hud.get("_pill") as Control).visible, "pill hidden while expanded")
	hud._process(MissionHud.AUTO_HIDE_S + 0.1)
	assert_false((hud.get("_bar") as Control).visible, "bar auto-collapses after timeout")
	assert_true((hud.get("_pill") as Control).visible, "compact pill appears on collapse")
	(hud.get("_pill") as Button).emit_signal("pressed")
	assert_true((hud.get("_bar") as Control).visible, "clicking pill re-expands bar")
	var mm: MissionMinimap = hud.get("_minimap") as MissionMinimap
	assert_true(mm != null, "minimap attached to MissionHud")
	var t := Node3D.new()
	add_child(t)
	t.global_position = Vector3(40.0, 0.0, -50.0)
	hud.set_target(t)
	assert_true(bool(mm.get("_has_target")), "minimap tracks active mission target")
	hud.set_target(null)
	assert_false(bool(mm.get("_has_target")), "minimap clears target when null")
	t.queue_free()
	hud.queue_free()
