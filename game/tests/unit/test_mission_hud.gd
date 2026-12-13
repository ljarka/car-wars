## T-054: `MissionHud` cards — intro GO, running bar + DONE, wrong answer shows the equation + retry.
extends TestCase


func test_cards_and_buttons() -> void:
	var hud := MissionHud.new()
	add_child(hud)
	await await_process_frames(1)
	var got: Array[String] = []
	hud.go_pressed.connect(func() -> void: got.append("go"))
	hud.retry_pressed.connect(func() -> void: got.append("retry"))
	hud.next_pressed.connect(func() -> void: got.append("next"))
	hud.show_intro(0, 6, "Jedź 2 + 3")
	assert_true(hud.card_open(), "intro card")
	hud.get("_primary").emit_signal("pressed")
	assert_eq(got, ["go"], "GO")
	var g: MissionGoal = MissionGoal.create({"kind": "knock_count", "max": 6}, MathQuiz.make(1, RandomNumberGenerator.new(), 1, 6))
	hud.show_running(g)
	assert_false(hud.card_open(), "card closed while driving")
	assert_true((hud.get("_done_btn") as Button).visible, "DONE for knock missions")
	g.on_prop_destroyed("lamp_post")
	hud.update_progress(g)
	assert_true((hud.get("_counter") as Label).text.ends_with("1"), "counter")
	hud.show_result({"passed": false, "equation": "2 + 3 = 5", "kind": "knock_count", "count": 4, "can_retry": true})
	assert_true((hud.get("_body") as Label).text.begins_with("2 + 3 = 5"), "equation shown")
	assert_true((hud.get("_secondary") as Button).visible, "two buttons")
	hud.get("_primary").emit_signal("pressed")
	hud.get("_secondary").emit_signal("pressed")
	assert_eq(got, ["go", "retry", "next"], "retry primary, next secondary")
	hud.show_summary(10, 18)
	assert_eq((hud.get("_stars") as Label).text.length(), 10, "10 stars")
	hud.queue_free()
