## Unit tests for ConnectionFsm (T-008a, specs/networking.md §1.2): valid lifecycle, 3 s STALLED,
## recovery on packet arrival, 8 s ENDED, immediate ENDED on transport disconnect, invalid guards.
extends TestCase


func test_stall_recovery_and_end_timeout_on_real_clock() -> void:
	var fsm: ConnectionFsm = ConnectionFsm.new(3000, 8000)
	assert_eq(fsm.state, ConnectionFsm.State.IDLE, "starts IDLE")
	assert_true(fsm.transition(ConnectionFsm.State.PERMISSION_GATE), "IDLE -> PERMISSION_GATE")
	assert_true(fsm.transition(ConnectionFsm.State.SCANNING), "PERMISSION_GATE -> SCANNING")
	assert_true(fsm.transition(ConnectionFsm.State.CONNECTING), "SCANNING -> CONNECTING")
	assert_true(fsm.transition(ConnectionFsm.State.CONNECTED), "CONNECTING -> CONNECTED")

	# 2.9 s later: still CONNECTED.
	RealClock.advance_virtual(2900.0)
	fsm.tick()
	assert_eq(fsm.state, ConnectionFsm.State.CONNECTED, "still CONNECTED at 2.9 s")

	# +0.1 s (= 3.0 s total): transitions to STALLED.
	RealClock.advance_virtual(100.0)
	fsm.tick()
	assert_eq(fsm.state, ConnectionFsm.State.STALLED, "STALLED at 3.0 s")

	# Packet arrives 2.0 s later: recovers to CONNECTED.
	RealClock.advance_virtual(2000.0)
	fsm.mark_packet_received()
	assert_eq(fsm.state, ConnectionFsm.State.CONNECTED, "recovered to CONNECTED")

	# Go silent again for 8.0 s total -> STALLED at 3 s, then ENDED at 8 s.
	RealClock.advance_virtual(3000.0)
	fsm.tick()
	assert_eq(fsm.state, ConnectionFsm.State.STALLED, "STALLED again at +3 s")
	RealClock.advance_virtual(5000.0)
	fsm.tick()
	assert_eq(fsm.state, ConnectionFsm.State.ENDED, "ENDED at +8 s")


func test_transport_disconnect_goes_straight_to_ended() -> void:
	var fsm: ConnectionFsm = ConnectionFsm.new()
	fsm.transition(ConnectionFsm.State.ADVERTISING)
	fsm.transition(ConnectionFsm.State.CONNECTING)
	fsm.transition(ConnectionFsm.State.CONNECTED)
	fsm.on_transport_disconnected("link_lost")
	assert_eq(fsm.state, ConnectionFsm.State.ENDED, "direct to ENDED on disconnect")
	fsm.reset()
	assert_eq(fsm.state, ConnectionFsm.State.IDLE, "reset returns to IDLE")


func test_invalid_transitions_rejected_and_logged() -> void:
	var logged: Array[String] = []
	var fsm: ConnectionFsm = ConnectionFsm.new()
	fsm.on_log = func(tag: String, _d: Dictionary) -> void: logged.append(tag)
	assert_false(fsm.transition(ConnectionFsm.State.CONNECTED), "IDLE -> CONNECTED rejected")
	assert_eq(fsm.state, ConnectionFsm.State.IDLE, "state unchanged")
	assert_eq(fsm.invalid_transitions.size(), 1, "recorded invalid transition")
	assert_eq(logged, ["fsm_invalid_transition"], "logged fsm_invalid_transition")
	fsm.transition(ConnectionFsm.State.ENDED)
	assert_false(fsm.transition(ConnectionFsm.State.CONNECTED), "ENDED -> CONNECTED rejected")
