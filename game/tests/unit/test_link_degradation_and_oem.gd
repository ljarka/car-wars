## T-024 unit tests: `LinkDegradation` ladder & recovery, `LobbyOemHints` OEM edge-case mapping,
## `NetCodecReliable` `link_quality` round-trip, and structured `COPY FOR AI` diagnostics.
extends TestCase


func test_degradation_ladder_steps_down_and_recovers() -> void:
	var deg: LinkDegradation = LinkDegradation.new()
	deg.degrade_rtt_ms = 150.0
	deg.degrade_drop_pct = 5.0
	deg.degrade_hold_ms = 2000.0
	deg.recover_hold_ms = 6000.0
	var events: Array[int] = []
	deg.stage_changed.connect(func(s: int, _p: int, _r: String) -> void: events.append(s))

	assert_eq(deg.effective_stage(), 0, "starts at stage 0")
	assert_eq(deg.effective_rate_hz(30), 30, "stage 0 keeps 30 Hz")
	assert_eq(deg.effective_projectile_cap(), 16, "stage 0 keeps 16 projectiles")

	for _i: int in 20:
		deg.record_rtt(200.0)
	var t: float = 0.0
	deg.step(t)
	assert_eq(deg.effective_stage(), 0, "must hold before stepping down")
	t += 2000.0
	deg.step(t)
	assert_eq(deg.effective_stage(), 1, "stage 1 after 2 s hold")
	assert_eq(deg.effective_rate_hz(30), 20, "stage 1: 20 Hz")
	assert_eq(deg.effective_projectile_cap(), 16, "stage 1: 16 proj")

	t += 2000.0
	deg.step(t)
	assert_eq(deg.effective_stage(), 2, "stage 2 after next 2 s hold")
	assert_eq(deg.effective_rate_hz(30), 20, "stage 2: 20 Hz")
	assert_eq(deg.effective_projectile_cap(), 8, "stage 2: 8 proj")

	t += 2000.0
	deg.step(t)
	assert_eq(deg.effective_stage(), 3, "stage 3 after next 2 s hold")
	assert_eq(deg.effective_rate_hz(30), 15, "stage 3: 15 Hz")
	assert_eq(deg.effective_projectile_cap(), 4, "stage 3: 4 proj")
	assert_true(deg.is_degraded(), "stage 3 reports degraded")

	for _i: int in 60:
		deg.record_rtt(30.0)
	t += 100.0
	deg.step(t)
	assert_eq(deg.effective_stage(), 3, "still stage 3 before recover hold")
	t += 6000.0
	deg.step(t)
	assert_eq(deg.effective_stage(), 2, "recovers 3 -> 2")
	t += 6000.0
	deg.step(t)
	assert_eq(deg.effective_stage(), 1, "recovers 2 -> 1")
	t += 6000.0
	deg.step(t)
	assert_eq(deg.effective_stage(), 0, "recovers 1 -> 0")
	assert_false(deg.is_degraded(), "not degraded at stage 0")
	assert_eq(events, [1, 2, 3, 2, 1, 0], "exact stage transitions")


func test_degradation_triggers_on_drop_rate_and_peer_stage() -> void:
	var deg: LinkDegradation = LinkDegradation.new()
	deg.degrade_drop_pct = 5.0
	deg.degrade_hold_ms = 1000.0
	for i: int in 20:
		deg.record_send(i >= 3)
	assert_true(deg.drop_pct() > 10.0, "drop pct computed")
	deg.step(0.0)
	deg.step(1000.0)
	assert_eq(deg.effective_stage(), 1, "drop rate triggers stage 1")
	deg.set_peer_stage(3)
	assert_eq(deg.effective_stage(), 3, "peer stage raises effective stage")
	deg.set_peer_stage(0)
	assert_eq(deg.effective_stage(), 1, "local stage still applies when peer clears")


func test_oem_hints_and_link_quality_codec_and_copy_for_ai() -> void:
	var h_gms: Dictionary = LobbyOemHints.classify_hint("update_required", true, true, true)
	assert_eq(str(h_gms["text_key"]), "LOBBY_OEM_GMS_UPDATE", "GMS update hint")
	var h_dis: Dictionary = LobbyOemHints.classify_hint("disabled", true, true, true)
	assert_eq(str(h_dis["text_key"]), "LOBBY_OEM_NEARBY_DISABLED", "Nearby disabled hint")
	var h_perm: Dictionary = LobbyOemHints.classify_hint("ok", false, true, true)
	assert_eq(str(h_perm["text_key"]), "LOBBY_OEM_PERMS_DENIED", "perm hint")
	assert_eq(str(h_perm["action"]), LobbyOemHints.ACTION_SETTINGS, "perm action")
	var h_bt: Dictionary = LobbyOemHints.classify_hint("ok", true, false, true)
	assert_eq(str(h_bt["text_key"]), "LOBBY_OEM_BT_OFF", "BT hint")
	assert_eq(str(h_bt["action"]), LobbyOemHints.ACTION_BLUETOOTH, "BT action")
	var h_loc: Dictionary = LobbyOemHints.classify_hint("ok", true, true, false)
	assert_eq(str(h_loc["text_key"]), "LOBBY_OEM_LOC_OFF", "Location hint")
	assert_eq(str(h_loc["action"]), LobbyOemHints.ACTION_LOCATION, "Location action")
	var h_ok: Dictionary = LobbyOemHints.classify_hint("ok", true, true, true)
	assert_eq(str(h_ok["text_key"]), "", "no hint when all healthy")

	var raw: PackedByteArray = NetCodecReliable.encode_link_quality(2, 185.5, 8.2)
	var dec: Dictionary = NetCodecReliable.decode_message(raw)
	assert_eq(str(dec.get("type", "")), NetCodecReliable.TYPE_LINK_QUALITY, "link_quality decoded")
	assert_eq(int(dec["stage"]), 2, "link_quality stage")
	assert_true(is_equal_approx(float(dec["rtt_p95_ms"]), 185.5), "link_quality rtt")

	var link: NetLink = NetLink.new()
	add_child(link)
	var snap: Dictionary = LobbyOemHints.build_debug_snapshot(link, null, true)
	assert_true(str(snap.get("net_diag", "")).contains("reconnects=0"), "net_diag formatted")
	var md: String = FlightLog.recorder.format_markdown_report("Network/2P", snap)
	assert_true(md.contains("**Net diagnostics:**") and md.contains("fsm_err=0"), "COPY FOR AI includes net_diag")
	link.queue_free()
