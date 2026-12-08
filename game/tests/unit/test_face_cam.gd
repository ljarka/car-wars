## Face-Cam PiP unit tests (ADR 0020, T-026a): mode cycling (Solo & 2P), tap/swipe gestures,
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


func test_2p_defaults_to_opponent_and_tap_flips_views() -> void:
	var fsm := FaceCamMode.new(FaceCamMode.Mode.SELF, false)
	fsm.set_opponent_available(true)
	assert_eq(fsm.mode, FaceCamMode.Mode.OPPONENT, "opponent joining shows the opponent first")
	assert_eq(fsm.toggle_view(), FaceCamMode.Mode.SELF, "tap -> SELF")
	assert_eq(fsm.toggle_view(), FaceCamMode.Mode.OPPONENT, "tap -> OPPONENT")
	fsm.set_opponent_available(true)
	assert_eq(fsm.mode, FaceCamMode.Mode.OPPONENT, "repeat availability keeps the view")
	fsm.mode = FaceCamMode.Mode.OFF
	fsm.set_opponent_available(false)
	fsm.set_opponent_available(true)
	assert_eq(fsm.mode, FaceCamMode.Mode.OFF, "a chosen OFF survives the opponent (re)joining")
	assert_eq(fsm.toggle_view(), FaceCamMode.Mode.OPPONENT, "restoring from OFF in 2P -> OPPONENT")
	var solo := FaceCamMode.new(FaceCamMode.Mode.SELF, false)
	assert_eq(solo.toggle_view(), FaceCamMode.Mode.SELF, "Solo tap keeps SELF")


func test_widget_tap_toggles_and_ignores_touch_emulated_mouse() -> void:
	var pip := FaceCamPip.new()
	add_child(pip)
	await get_tree().process_frame
	pip.set_opponent_available(true)
	assert_eq(pip.mode_state.mode, FaceCamMode.Mode.OPPONENT, "2P widget starts on the opponent")
	_tap(pip, Vector2(40, 40), 0)
	assert_eq(pip.mode_state.mode, FaceCamMode.Mode.SELF, "tap flips to SELF")
	var touch_down := InputEventScreenTouch.new()
	touch_down.pressed = true
	touch_down.position = Vector2(40, 40)
	pip._gui_input(touch_down)
	_tap(pip, Vector2(40, 40), InputEvent.DEVICE_ID_EMULATION)  # Android's mouse copy of the touch
	var touch_up := InputEventScreenTouch.new()
	touch_up.position = Vector2(42, 41)
	pip._gui_input(touch_up)
	assert_eq(pip.mode_state.mode, FaceCamMode.Mode.OPPONENT, "one touch = exactly one flip")
	pip.queue_free()
	await get_tree().process_frame


func _tap(pip: FaceCamPip, pos: Vector2, device: int) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = pos
		ev.device = device
		pip._gui_input(ev)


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
	down.position = Vector2(10, 40)
	pip._gui_input(down)

	var drag := InputEventMouseMotion.new()
	drag.position = Vector2(90, 40)
	pip._gui_input(drag)

	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = Vector2(90, 40)
	pip._gui_input(up)

	assert_eq(pip.mode_state.mode, FaceCamMode.Mode.OFF, "swipe right switches to OFF")
	assert_false(pip.get_node("Circle").visible, "circle hidden in OFF")
	assert_true(pip.get_node("CollapsedCam").visible, "collapsed button shown in OFF")

	pip.queue_free()
	await get_tree().process_frame


func test_horizon_leveling_keeps_selfie_upright_for_clockwise_tilt() -> void:
	var pip := FaceCamPip.new()
	var ctrl := PlayerInputController.new()
	add_child(ctrl)
	add_child(pip)
	await get_tree().process_frame
	pip.bind_controller(ctrl)
	# Clockwise tilt (+30 deg): selfie head leans counter-clockwise in texture, so shader needs +roll_rad.
	ctrl.gyro.raw_gravity = Vector3(4.905, -8.496, 0.0)
	ctrl.gyro.filtered_roll_deg = 30.0
	pip._process(0.016)
	var mat: ShaderMaterial = (pip.get_node("Circle") as TextureRect).material as ShaderMaterial
	var roll_rad: float = float(mat.get_shader_parameter("roll_rad"))
	assert_near(roll_rad, deg_to_rad(30.0), 0.01, "positive roll_rad cancels clockwise tilt")
	pip.queue_free()
	ctrl.queue_free()
	await get_tree().process_frame


func test_facecam_codec_round_trip_cap_and_wrap() -> void:
	var payload := PackedByteArray([0xFF, 0xD8, 0x11, 0x22, 0xFF, 0xD9])
	var wire: PackedByteArray = NetCodecFaceCam.encode(0x1234ABCD, 42, -23.5, payload)
	assert_eq(wire.size(), NetCodecFaceCam.HEADER_BYTES + payload.size(), "exact wire size")
	assert_eq(NetCodec.packet_type(wire), NetCodec.PacketType.FACE_CAM, "packet type 0x03")
	var dec: Dictionary = NetCodecFaceCam.decode(wire)
	assert_eq(int(dec["match_id_hash"]), 0x1234ABCD, "match_id_hash round-trip")
	assert_eq(int(dec["frame_seq"]), 42, "frame_seq round-trip")
	assert_near(float(dec["roll_deg"]), -23.5, 0.11, "roll_deg round-trip")
	assert_eq(dec["jpeg"], payload, "jpeg bytes round-trip")

	var oversize := PackedByteArray()
	oversize.resize(NetCodecFaceCam.MAX_JPEG_BYTES + 1)
	assert_true(NetCodecFaceCam.encode(1, 1, 0.0, oversize).is_empty(), "oversize rejected")
	assert_true(NetCodecFaceCam.is_newer_seq(0, 65535), "u16 wraparound newer")
	assert_false(NetCodecFaceCam.is_newer_seq(65535, 0), "u16 wraparound older")


func test_facecam_stream_adaptive_fps_degrades_and_recovers() -> void:
	var was_virt: bool = RealClock.is_virtual()
	RealClock.set_virtual(true, 1000.0)
	var pair: Array[MatchTransport] = LoopbackMatchTransport.create_pair(7)
	pair[0].call("connect_pair")
	var stream := FaceCamStream.new()
	add_child(stream)
	stream.setup(pair[0], "m1")
	assert_eq(stream.current_fps, 15, "starts at 15 FPS")

	# Sustained high RTT (160 ms) for 1.6 s -> drops 15 -> 8 FPS.
	stream.update_link_health(160.0, true)
	RealClock.advance_virtual(1600.0)
	assert_eq(stream.update_link_health(160.0, true), 8, "steps down to 8 FPS")

	# Continued pressure -> 4 FPS.
	RealClock.advance_virtual(1600.0)
	assert_eq(stream.update_link_health(180.0, true), 4, "steps down to 4 FPS")

	# Stable low RTT (30 ms) for 4.2 s -> recovers 4 -> 8 FPS.
	stream.update_link_health(30.0, true)
	RealClock.advance_virtual(4200.0)
	assert_eq(stream.update_link_health(30.0, true), 8, "recovers to 8 FPS")

	stream.teardown()
	stream.queue_free()
	RealClock.set_virtual(was_virt, 0.0)
	await get_tree().process_frame


class _BackpressureTransport:
	extends MatchTransport

	var allow_media: bool = false
	var sent_count: int = 0

	func is_connected_peer() -> bool:
		return true

	func send_media(_bytes: PackedByteArray) -> bool:
		if not allow_media:
			return false
		sent_count += 1
		return true


func test_facecam_stream_does_not_burn_interval_on_backpressure_drop() -> void:
	var was_virt: bool = RealClock.is_virtual()
	RealClock.set_virtual(true, 1000.0)
	var transport := _BackpressureTransport.new()
	var stream := FaceCamStream.new()
	add_child(stream)
	stream.setup(transport, "m1")

	var jpg := PackedByteArray([0xFF, 0xD8, 0x11, 0xFF, 0xD9])
	assert_false(stream.push_local_frame(jpg, 0.0), "rejected under backpressure")
	assert_eq(stream.frames_dropped, 1, "drop counted")

	# Transport clears 10 ms later (well under 66 ms / 500 ms interval): retry must succeed immediately.
	RealClock.advance_virtual(10.0)
	transport.allow_media = true
	assert_true(stream.push_local_frame(jpg, 0.0), "immediate retry succeeds once queue clears")
	assert_eq(stream.frames_sent, 1, "sent counted")
	assert_eq(transport.sent_count, 1, "transport received retry frame")

	stream.teardown()
	stream.queue_free()
	RealClock.set_virtual(was_virt, 0.0)
	await get_tree().process_frame



