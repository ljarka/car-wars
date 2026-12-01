## Face-Cam PiP unit tests (ADR 0020, T-026a): mode cycling (Solo & 2P), swipe gestures,
## AndroidBridge desktop no-ops, and hit_confirmed flash reaction.
extends TestCase


func test_solo_mode_cycles_self_and_off() -> void:
	var fsm := FaceCamMode.new(FaceCamMode.Mode.SELF, false)
	assert_eq(fsm.mode, FaceCamMode.Mode.SELF, "starts SELF")
	assert_true(fsm.is_active(), "active in SELF")
	assert_eq(fsm.player_slot(), 0, "slot 0 for SELF")
	assert_eq(fsm.label_key(), "FACECAM_YOU", "label key YOU")

	assert_eq(fsm.cycle(1), FaceCamMode.Mode.OFF, "swipe right -> OFF")
	assert_false(fsm.is_active(), "inactive in OFF")
	assert_eq(fsm.player_slot(), -1, "slot -1 in OFF")

	assert_eq(fsm.cycle(1), FaceCamMode.Mode.SELF, "swipe right wraps -> SELF")
	assert_eq(fsm.cycle(-1), FaceCamMode.Mode.OFF, "swipe left -> OFF")


func test_2p_mode_cycles_self_opponent_off_both_ways() -> void:
	var fsm := FaceCamMode.new(FaceCamMode.Mode.SELF, true)
	assert_eq(fsm.cycle(1), FaceCamMode.Mode.OPPONENT, "SELF -> OPPONENT")
	assert_eq(fsm.player_slot(), 1, "slot 1 for OPPONENT")
	assert_eq(fsm.label_key(), "FACECAM_OPPONENT", "label key OPPONENT")

	assert_eq(fsm.cycle(1), FaceCamMode.Mode.OFF, "OPPONENT -> OFF")
	assert_eq(fsm.cycle(1), FaceCamMode.Mode.SELF, "OFF -> SELF")

	assert_eq(fsm.cycle(-1), FaceCamMode.Mode.OFF, "reverse SELF -> OFF")
	assert_eq(fsm.cycle(-1), FaceCamMode.Mode.OPPONENT, "reverse OFF -> OPPONENT")

	fsm.set_opponent_available(false)
	assert_eq(fsm.mode, FaceCamMode.Mode.SELF, "dropping opponent falls back to SELF")


func test_android_bridge_face_cam_noops_on_desktop() -> void:
	var bridge: Node = get_node("/root/AndroidBridge")
	assert_false(bridge.call("has_camera_permission") as bool, "no camera perm on desktop")
	assert_false(bridge.call("has_front_camera") as bool, "no front cam on desktop")
	assert_false(bridge.call("start_face_cam", 15, 60, 0.25) as bool, "start returns false")
	assert_false(bridge.call("is_face_cam_running") as bool, "not running")
	bridge.call("update_face_cam_config", 10, 50, 0.3)
	bridge.call("stop_face_cam")


func test_widget_swipe_and_collapse() -> void:
	var pip := FaceCamPip.new()
	add_child(pip)
	await get_tree().process_frame
	assert_eq(pip.mode_state.mode, FaceCamMode.Mode.SELF, "initial SELF")
	assert_true(pip.get_node("Circle").visible, "circle visible in SELF")
	assert_false(pip.get_node("CollapsedCam").visible, "collapsed hidden in SELF")

	# Simulate horizontal swipe right inside the widget.
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = Vector2(20, 40)
	pip._gui_input(down)

	var drag := InputEventMouseMotion.new()
	drag.position = Vector2(70, 40)
	pip._gui_input(drag)

	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = Vector2(70, 40)
	pip._gui_input(up)

	assert_eq(pip.mode_state.mode, FaceCamMode.Mode.OFF, "swipe right switches to OFF")
	assert_false(pip.get_node("Circle").visible, "circle hidden in OFF")
	assert_true(pip.get_node("CollapsedCam").visible, "collapsed button shown in OFF")

	pip.queue_free()
	await get_tree().process_frame
