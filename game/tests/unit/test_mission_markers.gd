## T-054: `MissionMarkers` builds a gate / spots / beam and paints the right and wrong zones.
extends TestCase


func _quiz() -> MathQuiz:
	var q := MathQuiz.new()
	q.a = 2
	q.b = 3
	q.answer = 5
	q.choices = PackedInt32Array([6, 5, 4])
	q.correct_index = 1
	return q


func test_gate_spots_and_answer_colours() -> void:
	var mk := MissionMarkers.new()
	add_child(mk)
	var g: MissionGoal = MissionGoal.create({"kind": "pick_zone", "pos": [0, 0, 0], "yaw_deg": 0}, _quiz())
	mk.build(g)
	var labels: int = 0
	for c: Node in mk.get_children():
		if c is Label3D:
			labels += 1
	assert_eq(labels, 4, "3 lane numbers + the question board")
	assert_near(mk.target_position().x, 0.0, 0.01, "gate centre")
	g.tick(Vector3(-Tuning.get_float("match.mission_gate_lane_width_m"), 0.3, 0.0))
	mk.show_answer(g)
	var discs: Array[MeshInstance3D] = []
	for c: Node in mk.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh is CylinderMesh:
			discs.append(c as MeshInstance3D)
	assert_eq(discs.size(), 3, "3 lane discs")
	var right: Color = (discs[1].material_override as StandardMaterial3D).albedo_color
	var wrong: Color = (discs[0].material_override as StandardMaterial3D).albedo_color
	assert_eq(right, MissionMarkers.COL_RIGHT, "answer lane green")
	assert_eq(wrong, MissionMarkers.COL_WRONG, "picked lane red")
	mk.build(MissionGoal.create({"kind": "reach_zone", "pos": [5, 0, 5]}, null))
	await await_process_frames(1)
	assert_eq(mk.get_child_count(), 2, "reach: disc + beam")
	var fg: MissionGoal = MissionGoal.create({
		"kind": "fly_rings", "pickup_kind": "drone", "pickup_pos": [58, 32.3, -58],
		"yaw_deg": 90, "rings": [[30, 30, -58], [8, 25.5, -58]],
	}, null)
	mk.build(fg)
	assert_near(mk.target_position().x, 58.0, 0.01, "targets pickup before drone collected")
	fg.on_pickup("drone")
	mk.update_progress(fg)
	assert_near(mk.target_position().x, 30.0, 0.01, "targets ring 1 after drone collected")
	fg.tick(Vector3(30.0, 30.0, -58.0))
	mk.update_progress(fg)
	assert_near(mk.target_position().x, 8.0, 0.01, "targets ring 2 after ring 1 passed")
	mk.queue_free()
