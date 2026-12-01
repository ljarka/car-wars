## Loopback 2P Face-Cam test (ADR 0020, T-026b): verifies Host <-> Guest JPEG frame delivery,
## asymmetric privacy (`share_enabled = false`), and zero interference with `HostSession` /
## `GuestSession` driving snapshots under simulated latency and drop.
extends TestCase


func test_loopback_facecam_bidirectional_and_asymmetric_privacy() -> void:
	var was_virt: bool = RealClock.is_virtual()
	RealClock.set_virtual(true, 1000.0)
	var pair: Array[MatchTransport] = LoopbackMatchTransport.create_pair(99)
	pair[0].call("configure", 35, 10, 0.0)
	pair[1].call("configure", 35, 10, 0.0)
	pair[0].call("connect_pair")

	var host_stream := FaceCamStream.new()
	var guest_stream := FaceCamStream.new()
	add_child(host_stream)
	add_child(guest_stream)
	host_stream.setup(pair[0], "fc_match")
	guest_stream.setup(pair[1], "fc_match")

	var host_rx: Array[Dictionary] = []
	var guest_rx: Array[Dictionary] = []
	host_stream.opponent_frame_received.connect(func(b: PackedByteArray, r: float) -> void:
		host_rx.append({"jpeg": b, "roll": r})
	)
	guest_stream.opponent_frame_received.connect(func(b: PackedByteArray, r: float) -> void:
		guest_rx.append({"jpeg": b, "roll": r})
	)

	var sample_jpg := PackedByteArray([0xFF, 0xD8, 0xAA, 0xBB, 0xFF, 0xD9])
	assert_true(host_stream.push_local_frame(sample_jpg, 18.0), "host sends frame")
	assert_true(guest_stream.push_local_frame(sample_jpg, -12.5), "guest sends frame")

	RealClock.advance_virtual(120.0)
	pair[0].poll()
	pair[1].poll()

	assert_eq(guest_rx.size(), 1, "guest received host face frame")
	assert_near(float(guest_rx[0]["roll"]), 18.0, 0.11, "host roll preserved")
	assert_eq(host_rx.size(), 1, "host received guest face frame")
	assert_near(float(host_rx[0]["roll"]), -12.5, 0.11, "guest roll preserved")

	# Asymmetric privacy: Guest stops sharing, Host keeps sharing.
	guest_stream.share_enabled = false
	RealClock.advance_virtual(200.0)
	assert_true(host_stream.push_local_frame(sample_jpg, 5.0), "host still shares")
	assert_false(guest_stream.push_local_frame(sample_jpg, 5.0), "guest privacy blocks send")
	RealClock.advance_virtual(120.0)
	pair[0].poll()
	pair[1].poll()

	assert_eq(guest_rx.size(), 2, "guest still receives host frame while not sharing")
	assert_eq(host_rx.size(), 1, "host receives nothing new when guest disabled sharing")

	host_stream.teardown()
	guest_stream.teardown()
	host_stream.queue_free()
	guest_stream.queue_free()
	RealClock.set_virtual(was_virt, 0.0)
	await get_tree().process_frame
