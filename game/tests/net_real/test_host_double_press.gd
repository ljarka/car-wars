## Real-socket regression (owner report 2026-12-05): pressing HOST twice on the 2P Wireless screen
## must not tear down and re-bind the live listener — the second press is a no-op while the Host
## is advertising and waiting for a peer. Desktop: AndroidBridge no-ops, so this exercises the LAN
## path (ENet bind on the real port).
extends TestCase

const NET_SPIKE_SCENE: String = "res://ui/net_spike.tscn"


func test_double_host_press_keeps_the_same_listener() -> void:
	var spike: NetSpike = (load(NET_SPIKE_SCENE) as PackedScene).instantiate() as NetSpike
	add_child(spike)
	await await_process_frames(2)
	spike.call("_request_and_run", "host")
	var lan: LanMatchTransport = spike.get("_lan") as LanMatchTransport
	assert_true(lan != null, "first press creates the LAN listener")
	assert_true(lan.bound_port > 0, "listener bound a real port")
	assert_eq(lan.fsm.state, ConnectionFsm.State.ADVERTISING, "host is advertising")
	spike.call("_request_and_run", "host")
	var lan2: LanMatchTransport = spike.get("_lan") as LanMatchTransport
	assert_true(lan2 == lan, "second press keeps the same transport (no teardown/re-bind)")
	assert_eq(lan2.bound_port, lan.bound_port, "port unchanged")
	assert_eq(lan2.fsm.state, ConnectionFsm.State.ADVERTISING, "still advertising")
	spike.call("_teardown_net")
	await await_process_frames(2)
	spike.queue_free()
	await await_process_frames(2)


func test_host_press_after_leave_starts_a_fresh_listener() -> void:
	var spike: NetSpike = (load(NET_SPIKE_SCENE) as PackedScene).instantiate() as NetSpike
	add_child(spike)
	await await_process_frames(2)
	spike.call("_request_and_run", "host")
	var first: LanMatchTransport = spike.get("_lan") as LanMatchTransport
	assert_true(first != null, "hosting")
	spike.call("_disconnect_to_setup")
	assert_true(spike.get("_lan") == null, "leave tears the listener down")
	spike.call("_request_and_run", "host")
	var second: LanMatchTransport = spike.get("_lan") as LanMatchTransport
	assert_true(second != null and second != first, "after Leave a new press hosts again")
	assert_eq(second.fsm.state, ConnectionFsm.State.ADVERTISING, "fresh listener advertising")
	spike.call("_teardown_net")
	await await_process_frames(2)
	spike.queue_free()
	await await_process_frames(2)
