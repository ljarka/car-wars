## T-029: dragging over the Garage 3D view turns the car and pauses the auto-spin, which eases back
## after release; the landing sound is preloaded and starts before touchdown by the output lead.
extends TestCase


func _press(drag: GarageTurntableDrag, pressed: bool) -> void:
	var e: InputEventMouseButton = InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	assert_true(drag.handle(e), "button consumed")


func _move(drag: GarageTurntableDrag, dx: float) -> void:
	var m: InputEventMouseMotion = InputEventMouseMotion.new()
	m.relative = Vector2(dx, 0.0)
	drag.handle(m)


func test_drag_turns_pauses_and_resumes() -> void:
	var table: Node3D = Node3D.new()
	var drag: GarageTurntableDrag = GarageTurntableDrag.new(table)
	drag.step(0.5)
	assert_true(table.rotation.y > 0.0, "spins by itself")
	_press(drag, true)
	var before: float = table.rotation.y
	_move(drag, 100.0)
	var per_px: float = deg_to_rad(Tuning.get_float("controls.garage_drag_deg_per_px"))
	assert_near(table.rotation.y - before, 100.0 * per_px, 0.0001, "follows the finger")
	var held: float = table.rotation.y
	drag.step(0.5)
	assert_eq(table.rotation.y, held, "no auto-spin while touched")
	_press(drag, false)
	assert_eq(drag.auto_speed(), 0.0, "auto-spin paused right after release")
	for i: int in range(int((Tuning.get_float("controls.garage_resume_delay_s") + 1.0) / 0.1)):
		drag.step(0.1)
	assert_near(drag.auto_speed(), GarageTurntableDrag.AUTO_RAD_PER_S, 0.0001, "auto-spin back")
	table.free()


func test_landing_sound_starts_before_touchdown() -> void:
	var car: Node3D = Node3D.new()
	var table: Node3D = Node3D.new()
	add_child(table)
	table.add_child(car)
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	add_child(player)
	var anim: GarageDropAnim = GarageDropAnim.new()
	anim.bind(car, 0.0, table, 1400.0, true, player, VehicleRegistry.VIPER)
	assert_true(player.stream != null, "sound preloaded at spawn")
	assert_false(anim.is_sound_started(), "silent while high up")
	var lead: float = GarageDropAnim.sound_lead_s()
	var started_at: float = -1.0
	while anim.is_falling():
		var t: float = anim.time_to_touchdown()
		anim.step(1.0 / 120.0)
		if anim.is_sound_started() and started_at < 0.0:
			started_at = t
	assert_true(anim.is_sound_started(), "played by touchdown")
	assert_true(started_at >= 0.0 and started_at <= lead + 1.0 / 120.0 + 0.0001,
			"started within the lead before impact (%.3f s, lead %.3f s)" % [started_at, lead])
	player.queue_free()
	table.queue_free()
