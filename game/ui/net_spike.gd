## 2P Wireless screen (T-008c + T-009 + T-022 + T-026b): 1-tap Nearby + LAN discovery, manual IP
## fallback. `MatchSession` runs the handshake / session tuning; the Host picks the arena and
## starts; `match_start` launches a real Best-of-3 `BattleScene` via `NetBattle` (not a sandbox).
## Public: `REF_ID`, `transport`, `is_host`.
class_name NetSpike
extends Node

const REF_ID: String = "ui:net_spike"
const LAST_IP_PATH: String = "user://last_lan_ip.txt"
const DEBUG_IMPULSE: Vector3 = Vector3(0.0, 5.5, -12.0)

var transport: MatchTransport = null
var is_host: bool = false

var _lan: LanMatchTransport = null
var _nearby: NearbyMatchTransport = null
var _lan_disc: LanDiscovery = LanDiscovery.new()
var _finder: HostFinder = HostFinder.new()
var _match_session: MatchSession = null
var _net_battle: NetBattle = null
var _host_arena: String = ArenaRegistry.DESERT_CANYON
var _pending_action: String = ""
var _slowmo_until_ms: int = 0
var _last_log_ms: int = 0

@onready var _arena_slot: Node = $ArenaSlot
@onready var _setup_bg: ColorRect = $UiLayer/SetupBg
@onready var _setup_panel: PanelContainer = $UiLayer/SetupPanel
@onready var _status: Label = $UiLayer/SetupPanel/Box/Status
@onready var _hosts_list: NetHostList = $UiLayer/SetupPanel/Box/HostsList
@onready var _ip_edit: LineEdit = $UiLayer/SetupPanel/Box/ManualRow/IpEdit
@onready var _arena_btn: Button = $UiLayer/SetupPanel/Box/ArenaBtn
@onready var _start_btn: Button = $UiLayer/SetupPanel/Box/StartBtn
@onready var _hud_bar: HBoxContainer = $UiLayer/HudBar
@onready var _telemetry: Label = $UiLayer/HudBar/Telemetry
@onready var _impulse_btn: Button = $UiLayer/HudBar/ImpulseBtn
@onready var _slowmo_btn: Button = $UiLayer/HudBar/SlowMoBtn
@onready var _rematch_btn: Button = $UiLayer/HudBar/RematchBtn


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	($UiLayer/SetupPanel/Box/Title as Label).text = tr("NET_WIRELESS_TITLE")
	var host_btn: Button = $UiLayer/SetupPanel/Box/Actions/HostBtn as Button
	var scan_btn: Button = $UiLayer/SetupPanel/Box/Actions/ScanBtn as Button
	var join_btn: Button = $UiLayer/SetupPanel/Box/ManualRow/JoinBtn as Button
	var back_btn: Button = $UiLayer/SetupPanel/Box/BackBtn as Button
	var leave_btn: Button = $UiLayer/HudBar/LeaveBtn as Button
	host_btn.text = tr("NET_HOST_P1"); scan_btn.text = tr("NET_FIND_HOSTS")
	join_btn.text = tr("NET_JOIN_IP_BTN"); back_btn.text = tr("SETTINGS_BACK")
	_impulse_btn.text = tr("NET_BTN_IMPULSE"); _slowmo_btn.text = tr("NET_BTN_SLOWMO")
	leave_btn.text = tr("NET_BTN_LEAVE"); _rematch_btn.text = tr("NET_REMATCH")
	_ip_edit.placeholder_text = tr("NET_IP_PLACEHOLDER")
	_ip_edit.text = FileAccess.get_file_as_string(LAST_IP_PATH).strip_edges() if FileAccess.file_exists(LAST_IP_PATH) else ""
	var my_ip: String = LanMatchTransport.local_ipv4()
	_status.text = tr("NET_READY_HINT") % (my_ip if my_ip != "" else "Nearby")
	host_btn.pressed.connect(func() -> void: _request_and_run("host"))
	scan_btn.pressed.connect(func() -> void: _request_and_run("scan"))
	join_btn.pressed.connect(_start_manual_join)
	back_btn.pressed.connect(func() -> void: _teardown_net(); SceneRouter.call_deferred("goto_title"))
	_arena_btn.pressed.connect(_cycle_arena)
	_start_btn.pressed.connect(func() -> void: _match_session.start_match())
	_rematch_btn.pressed.connect(_on_rematch)
	_impulse_btn.pressed.connect(func() -> void:
		if _net_battle != null and _net_battle.host_session != null:
			_net_battle.host_session.apply_external_impulse(1, DEBUG_IMPULSE, Vector3(0.0, 4.0, 0.0)))
	_slowmo_btn.pressed.connect(func() -> void:
		if is_host: Engine.time_scale = 0.35; _slowmo_until_ms = RealClock.now_ms() + 600)
	leave_btn.pressed.connect(_disconnect_to_setup)
	_finder.changed.connect(_hosts_list.rebuild)
	_hosts_list.join_requested.connect(_join_discovered)
	_lan_disc.host_found.connect(_finder.add_lan)
	_lan_disc.host_lost.connect(_finder.remove_lan)
	_arena_btn.text = tr("NET_ARENA") % tr(ArenaRegistry.name_key(_host_arena))
	_arena_btn.visible = false; _start_btn.visible = false; _rematch_btn.visible = false
	if AndroidBridge != null:
		AndroidBridge.permissions_result.connect(_on_permissions_result)


func _exit_tree() -> void:
	if AndroidBridge != null and AndroidBridge.permissions_result.is_connected(_on_permissions_result):
		AndroidBridge.permissions_result.disconnect(_on_permissions_result)
	_teardown_net()
	Engine.time_scale = 1.0


func _process(_delta: float) -> void:
	if transport != null:
		transport.poll()
	else:
		if _lan != null: _lan.poll()
		if _nearby != null: _nearby.poll()
		_lan_disc.poll()
	if _slowmo_until_ms > 0 and RealClock.now_ms() >= _slowmo_until_ms:
		_slowmo_until_ms = 0; Engine.time_scale = 1.0
	if _net_battle != null:
		_update_telemetry()


func _physics_process(_delta: float) -> void:
	if _net_battle == null or _net_battle.battle == null or _net_battle.battle.controller == null:
		return
	var inp: PlayerInput = _net_battle.battle.controller.current_input()
	if _net_battle.host_session != null: _net_battle.host_session.set_host_input(inp)
	elif _net_battle.guest_session != null: _net_battle.guest_session.set_local_input(inp)


func _request_and_run(action: String) -> void:
	if _pending_action != "":
		return  # a permission request is already in flight; extra taps must not stack requests
	if AndroidBridge != null and AndroidBridge.is_available() and not AndroidBridge.has_wireless_permissions():
		_pending_action = action
		_status.text = tr("NET_PERM_REQUESTING")
		AndroidBridge.request_wireless_permissions()
		return
	if action == "host": _start_host()
	else: _start_scan()


func _on_permissions_result(granted: bool) -> void:
	var act: String = _pending_action
	_pending_action = ""
	if act == "": return
	if not granted: _status.text = tr("NET_PERM_DENIED_LAN_ONLY")
	if act == "host": _start_host()
	else: _start_scan()


func _start_host() -> void:
	# Second Host tap while advertising is a no-op: never teardown/re-bind the live transports.
	if is_host and transport == null and _net_battle == null and _lan != null and _lan.fsm.state == ConnectionFsm.State.ADVERTISING:
		return
	_teardown_net(); is_host = true
	var inst_id: String = "%08x" % (randi() & 0x7FFFFFFF)
	var s_ms: int = Tuning.get_int("net.stall_timeout_ms")
	var e_ms: int = Tuning.get_int("net.end_timeout_ms")
	_lan = LanMatchTransport.new(s_ms, e_ms)
	_lan.peer_connected.connect(func(pid: String) -> void: _on_connected(_lan, pid))
	if _lan.host(LanMatchTransport.DEFAULT_PORT) == OK:
		_lan_disc.start_advertising("CarWars P1", inst_id, _lan.bound_port)
	var nearby_ok: bool = _make_nearby(s_ms, e_ms, inst_id)
	var my_ip: String = LanMatchTransport.local_ipv4()
	_status.text = tr("NET_HOSTING_WAIT") % ["Nearby + Wi-Fi" if nearby_ok else "Wi-Fi", my_ip if my_ip != "" else "—"]
	_arena_btn.visible = true
	_arena_btn.text = tr("NET_ARENA") % tr(ArenaRegistry.name_key(_host_arena))
	_log_net("host_started", {"nearby": nearby_ok, "ip": my_ip})


func _start_scan() -> void:
	_teardown_net(); is_host = false; _finder.clear()
	_lan_disc.start_scanning()
	var nearby_ok: bool = _make_nearby(Tuning.get_int("net.stall_timeout_ms"), Tuning.get_int("net.end_timeout_ms"), "")
	_status.text = tr("NET_SCANNING_HOSTS") % ("Nearby + Wi-Fi" if nearby_ok else "Wi-Fi")
	_hosts_list.rebuild([])


## Shared Nearby transport factory: `inst_id` non-empty = advertising (Host), empty = scanning.
func _make_nearby(s_ms: int, e_ms: int, inst_id: String) -> bool:
	if AndroidBridge == null or not AndroidBridge.is_available() or not AndroidBridge.has_wireless_permissions():
		return false
	_nearby = NearbyMatchTransport.new(s_ms, e_ms)
	_nearby.peer_connected.connect(func(pid: String) -> void: _on_connected(_nearby, pid))
	_nearby.connection_error.connect(func(r: String) -> void: _status.text = "Nearby: %s" % r)
	if inst_id != "":
		return _nearby.start_advertising("CarWars P1", inst_id)
	_nearby.host_found.connect(_finder.add_nearby)
	_nearby.host_lost.connect(_finder.remove_nearby)
	return _nearby.start_scanning()


func _join_discovered(entry: Dictionary) -> void:
	var target: Dictionary = HostFinder.join_target(entry)  # LAN preferred over Nearby (§1)
	if str(target.get("kind", "")) == "nearby" and _nearby != null:
		_lan_disc.stop()
		_status.text = tr("NET_CONNECTING_TO") % str(entry.get("name", "Host"))
		_nearby.connect_to_host(str(target["ep"]), "CarWars P2")
		return
	if str(target.get("kind", "")) == "lan":
		_join_lan_ip(str(target["ip"]), int(target["port"]))


func _start_manual_join() -> void:
	var ip: String = _ip_edit.text.strip_edges()
	if ip == "":
		_status.text = tr("NET_ERR_EMPTY_IP"); return
	var f: FileAccess = FileAccess.open(LAST_IP_PATH, FileAccess.WRITE)
	if f != null: f.store_string(ip)
	_join_lan_ip(ip, LanMatchTransport.DEFAULT_PORT)


func _join_lan_ip(ip: String, port: int) -> void:
	_teardown_net(); is_host = false
	_lan = LanMatchTransport.new(Tuning.get_int("net.stall_timeout_ms"), Tuning.get_int("net.end_timeout_ms"))
	_lan.peer_connected.connect(func(pid: String) -> void: _on_connected(_lan, pid))
	if _lan.join(ip, port) != OK:
		_status.text = tr("NET_ERR_CONNECT") % ip; _teardown_net(); return
	_status.text = tr("NET_CONNECTING_TO") % ip


func _on_connected(winner: MatchTransport, peer_id: String) -> void:
	if transport != null: return
	transport = winner; _lan_disc.stop()
	if _lan != null and _lan != winner: _lan.close(); _lan = null
	if _nearby != null and _nearby != winner: _nearby.close(); _nearby = null
	transport.peer_disconnected.connect(func(_id: String, r: String) -> void:
		_log_net("disconnected", {"reason": r}); _disconnect_to_setup(); _status.text = tr("NET_DISCONNECTED") % r)
	_log_net("connected", {"transport": transport.transport_name(), "role": "host" if is_host else "guest", "peer": peer_id})
	_match_session = MatchSession.new()
	add_child(_match_session)
	_match_session.lobby_ready.connect(_on_lobby_ready)
	_match_session.match_starting.connect(_on_match_starting)
	_match_session.rejected.connect(_on_rejected)
	_match_session.peer_left.connect(func() -> void: _disconnect_to_setup())
	_match_session.rematch_ready.connect(_on_rematch_ready)
	_match_session.setup(transport, is_host, SandboxVehicles.player_vehicle, _host_arena,
		"Host" if is_host else "Guest")
	_status.text = tr("NET_HELLO_WAIT")


func _on_lobby_ready(_peer_car: String, _arena_id: String) -> void:
	_start_btn.visible = is_host
	_status.text = tr("NET_LOBBY_READY_HOST" if is_host else "NET_LOBBY_READY_GUEST")
	_log_net("lobby_ready", {"host": is_host, "arena": _match_session.arena_id})


func _on_match_starting(msg: Dictionary) -> void:
	if _net_battle != null:
		_net_battle.teardown()
		_net_battle.queue_free()
		_net_battle = null
	_setup_bg.visible = false; _setup_panel.visible = false; _hud_bar.visible = true
	_impulse_btn.visible = is_host; _slowmo_btn.visible = is_host; _rematch_btn.visible = false
	_net_battle = NetBattle.new()
	add_child(_net_battle)
	_net_battle.match_finished.connect(func(_w: int, _hw: int, _gw: int) -> void:
		_rematch_btn.visible = true
		_status.text = tr("NET_MATCH_OVER"))
	_net_battle.launch(_arena_slot, transport, is_host, msg)
	_log_net("match_start", {"match_id": str(msg["match_id"]), "arena": str(msg["arena"]), "host": is_host})


func _on_rematch() -> void:
	_rematch_btn.disabled = true
	_status.text = tr("NET_REMATCH_WAIT")
	_match_session.vote_rematch()


func _on_rematch_ready() -> void:
	if is_host: _match_session.start_match()
	else: _status.text = tr("NET_REMATCH_WAIT")


func _on_rejected(reason: String) -> void:
	_status.text = tr("NET_REJECTED") % reason
	_log_net("rejected", {"reason": reason})
	_teardown_net()


func _cycle_arena() -> void:
	var ids: PackedStringArray = ArenaRegistry.ids()
	var idx: int = maxi(ids.find(_host_arena), 0)
	_host_arena = ids[(idx + 1) % ids.size()]
	if _match_session != null:
		_match_session.set_arena(_host_arena)
	_arena_btn.text = tr("NET_ARENA") % tr(ArenaRegistry.name_key(_host_arena))


func _update_telemetry() -> void:
	var tname: String = transport.transport_name().to_upper() if transport != null else "—"
	var hs: HostSession = _net_battle.host_session
	var gs: GuestSession = _net_battle.guest_session
	if is_host and hs != null:
		_telemetry.text = "%s HOST | snaps:%d | starv:%d" % [tname, hs.snapshots_sent, hs.input_queue.starved_ticks]
	elif gs != null:
		_telemetry.text = "%s GUEST | RTT:%dms | corr:%.2fm" % [tname, int(roundf(gs.rtt_ms)), gs.prediction.last_pos_error]
	if RealClock.now_ms() - _last_log_ms >= 2000:
		_last_log_ms = RealClock.now_ms(); _log_net("telemetry", {"text": _telemetry.text})


func _disconnect_to_setup() -> void:
	_teardown_net()
	Engine.time_scale = 1.0; _slowmo_until_ms = 0; get_tree().paused = false
	_hud_bar.visible = false; _setup_bg.visible = true; _setup_panel.visible = true
	_rematch_btn.visible = false; _rematch_btn.disabled = false
	_start_btn.visible = false; _arena_btn.visible = is_host


func _teardown_net() -> void:
	if _net_battle != null: _net_battle.teardown(); _net_battle.queue_free(); _net_battle = null
	if _match_session != null: _match_session.teardown(); _match_session.queue_free(); _match_session = null
	_lan_disc.stop()
	if transport != null: transport.close(); transport = null
	if _lan != null: _lan.close(); _lan = null
	if _nearby != null: _nearby.close(); _nearby = null
	Authority.is_authority = true; Authority.local_slot = 0


func _log_net(event: String, data: Dictionary) -> void:
	if FlightLog != null: FlightLog.note(FlightRecorder.Category.NET, "%s %s" % [event, JSON.stringify(data)])
