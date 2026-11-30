## Unit tests for LoopbackMatchTransport (T-008a, specs/networking.md §1): paired signals,
## byte-copy isolation, RealClock latency/jitter delivery, fast drop vs reliable FIFO guarantee.
extends TestCase


func test_connect_byte_isolation_and_latency() -> void:
	var pair: Array[LoopbackMatchTransport] = LoopbackMatchTransport.create_pair(42)
	var host: LoopbackMatchTransport = pair[0]
	var guest: LoopbackMatchTransport = pair[1]
	host.configure(50, 0, 0.0)
	guest.configure(50, 0, 0.0)

	var events: Array[String] = []
	host.peer_connected.connect(func(pid: String) -> void: events.append("h:" + pid))
	guest.peer_connected.connect(func(pid: String) -> void: events.append("g:" + pid))
	host.connect_pair()
	assert_eq(events, ["h:guest", "g:host"], "both sides emit peer_connected")

	var received: Array[PackedByteArray] = []
	guest.packet_received.connect(func(b: PackedByteArray, _rel: bool) -> void: received.append(b))

	var payload: PackedByteArray = PackedByteArray([1, 2, 3, 4])
	assert_true(host.send_reliable(payload), "send_reliable succeeds")
	payload[0] = 99  # Mutating sender buffer must not affect queued bytes.

	RealClock.advance_virtual(49.0)
	guest.poll()
	assert_eq(received.size(), 0, "not delivered before latency")

	RealClock.advance_virtual(1.0)
	guest.poll()
	assert_eq(received.size(), 1, "delivered at exact latency")
	assert_eq(received[0], PackedByteArray([1, 2, 3, 4]), "bytes copied, not aliased")

	var disc: Array[String] = []
	guest.peer_disconnected.connect(func(_p: String, r: String) -> void: disc.append(r))
	host.disconnect_pair("done")
	assert_eq(disc, ["done"], "peer_disconnected propagated")
	assert_false(host.is_connected_peer() or guest.is_connected_peer(), "both disconnected")


func test_fast_drops_but_reliable_never_drops_or_reorders() -> void:
	var pair: Array[LoopbackMatchTransport] = LoopbackMatchTransport.create_pair(7)
	var host: LoopbackMatchTransport = pair[0]
	var guest: LoopbackMatchTransport = pair[1]
	host.configure(40, 20, 0.5)
	host.connect_pair()

	var rel_seqs: Array[int] = []
	var fast_count: int = 0
	guest.packet_received.connect(func(b: PackedByteArray, rel: bool) -> void:
		if rel:
			rel_seqs.append(int(b[0]))
		else:
			fast_count += 1)

	for i: int in 40:
		RealClock.advance_virtual(5.0)
		host.send_reliable(PackedByteArray([i]))
		host.send_fast(PackedByteArray([i]))
		guest.poll()
	RealClock.advance_virtual(5000.0)
	guest.poll()

	assert_eq(rel_seqs.size(), 40, "all 40 reliable packets delivered")
	for i: int in 40:
		assert_eq(rel_seqs[i], i, "reliable FIFO order preserved at %d" % i)
	assert_true(host.dropped_fast > 0 and fast_count < 40, "fast packets dropped at 50%% drop_rate")
