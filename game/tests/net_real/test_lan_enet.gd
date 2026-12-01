## Real-socket ENet LAN transport test (T-008c, ADR 0006): wall clock, ephemeral port on 127.0.0.1.
## Verifies connect, reliable + fast packet exchange, STALLED timeout, and clean ENDED on close.
extends TestCase


func test_lan_connect_exchange_stall_and_close() -> void:
	var host := LanMatchTransport.new(250, 2000)
	var guest := LanMatchTransport.new(250, 2000)
	assert_eq(host.host(0), OK, "host binds ephemeral port")
	assert_true(host.bound_port > 0, "ephemeral port assigned")
	assert_eq(guest.join("127.0.0.1", host.bound_port), OK, "guest starts connect")

	var host_rx: Array[Dictionary] = []
	var guest_rx: Array[Dictionary] = []
	host.packet_received.connect(func(b: PackedByteArray, rel: bool) -> void:
		host_rx.append({"bytes": b, "reliable": rel})
	)
	guest.packet_received.connect(func(b: PackedByteArray, rel: bool) -> void:
		guest_rx.append({"bytes": b, "reliable": rel})
	)

	var deadline_ms: int = Time.get_ticks_msec() + 3000
	while not (host.is_connected_peer() and guest.is_connected_peer()) \
			and Time.get_ticks_msec() < deadline_ms:
		host.poll()
		guest.poll()
		OS.delay_msec(5)

	assert_true(host.is_connected_peer(), "host connected")
	assert_true(guest.is_connected_peer(), "guest connected")
	assert_eq(host.fsm.state, ConnectionFsm.State.CONNECTED, "host FSM CONNECTED")
	assert_eq(guest.fsm.state, ConnectionFsm.State.CONNECTED, "guest FSM CONNECTED")

	assert_true(host.send_reliable(PackedByteArray([0x10, 1, 2])), "host reliable send")
	assert_true(host.send_fast(PackedByteArray([0x02, 3, 4])), "host fast send")
	assert_true(guest.send_fast(PackedByteArray([0x01, 5, 6])), "guest fast send")

	deadline_ms = Time.get_ticks_msec() + 2000
	while (host_rx.size() < 1 or guest_rx.size() < 2) and Time.get_ticks_msec() < deadline_ms:
		host.poll()
		guest.poll()
		OS.delay_msec(5)

	assert_eq(host_rx.size(), 1, "host received guest fast packet")
	assert_false(bool(host_rx[0]["reliable"]), "guest packet came on fast channel")
	assert_eq(guest_rx.size(), 2, "guest received reliable + fast packets")

	# Silence for > stall_ms (250 ms) triggers STALLED.
	OS.delay_msec(300)
	host.poll()
	assert_eq(host.fsm.state, ConnectionFsm.State.STALLED, "silence triggers STALLED")

	# Closing guest brings both cleanly to ENDED.
	guest.close()
	deadline_ms = Time.get_ticks_msec() + 2000
	while host.is_connected_peer() and Time.get_ticks_msec() < deadline_ms:
		host.poll()
		OS.delay_msec(5)

	assert_eq(guest.fsm.state, ConnectionFsm.State.ENDED, "guest FSM ENDED on close")
	assert_eq(host.fsm.state, ConnectionFsm.State.ENDED, "host FSM ENDED on peer disconnect")
	host.close()
