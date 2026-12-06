## 2P debug screen (T-008c/T-009/T-022/T-026b), Sandbox only (players use `WirelessLobby`):
## discovery + manual IP, Host-picked arena, Host `IMPULSE` / `SLOW-MO` buttons, telemetry bar.
## Transports live in `link` (`NetLink`); `MatchSession` handshake → `NetBattle` Best-of-3.
## Public: `REF_ID`, `link`, `transport`, `is_host`.
class_name NetSpike
extends Node

const REF_ID: String = "ui:net_spike"
const DEBUG_IMPULSE: Vector3 = Vector3(0.0, 5.5, -12.0)
const DEBUG_IMPULSE_OFFSET: Vector3 = Vector3(0.0, 4.0, 0.0)
const TELEMETRY_LOG_MS: int = 2000

var link: NetLink = NetLink.new()
var transport: MatchTransport:
	get:
		return link.transport
var is_host: bool:
	get:
		return link.is_host

var _match_session: MatchSession = null
var _net_battle: NetBattle = null
var _host_arena: String = ArenaRegistry.DESERT_CANYON
var _gate: NetPermissionGate = NetPermissionGate.new()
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


## Children added here (not in `_ready`) are freed with the screen even if it never enters the tree.
func _init() -> void:
	add_child(link)
	add_child(_gate)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_gate.run.connect(_run)
	_gate.status.connect(func(key: String) -> void: _status.text = tr(key))
	link.connected.connect(_on_connected)
	link.disconnected.connect(_on_disconnected)
	link.join_failed.connect(func(ip: String, _r: String, _h: String) -> void: _status.text = tr("NET_ERR_CONNECT") % ip)
	link.nearby_error.connect(func(reason: String) -> void: _status.text = "Nearby: %s" % reason)
	link.finder.changed.connect(_hosts_list.rebuild)
	($UiLayer/SetupPanel/Box/Title as Label).text = tr("NET_WIRELESS_TITLE")
	var host_btn: Button = $UiLayer/SetupPanel/Box/Actions/HostBtn as Button
	var scan_btn: Button = $UiLayer/SetupPanel/Box/Actions/ScanBtn as Button
	var join_btn: Button = $UiLayer/SetupPanel/Box/ManualRow/JoinBtn as Button
	var back_btn: Button = $UiLayer/SetupPanel/Box/BackBtn as Button
	var leave_btn: Button = $UiLayer/HudBar/LeaveBtn as Button
	host_btn.text = tr("NET_HOST_P1")
	scan_btn.text = tr("NET_FIND_HOSTS")
	join_btn.text = tr("NET_JOIN_IP_BTN")
	back_btn.text = tr("SETTINGS_BACK")
	_impulse_btn.text = tr("NET_BTN_IMPULSE")
	_slowmo_btn.text = tr("NET_BTN_SLOWMO")
	leave_btn.text = tr("NET_BTN_LEAVE")
	_rematch_btn.text = tr("NET_REMATCH")
	_ip_edit.placeholder_text = tr("NET_IP_PLACEHOLDER")
	_ip_edit.text = NetLink.load_last_ip()
	_status.text = tr("NET_READY_HINT") % NetLink.local_ip_or("Nearby")
	host_btn.pressed.connect(func() -> void: _request_and_run("host"))
	scan_btn.pressed.connect(func() -> void: _request_and_run("scan"))
	join_btn.pressed.connect(_start_manual_join)
	back_btn.pressed.connect(_on_back)
	_arena_btn.pressed.connect(_cycle_arena)
	_start_btn.pressed.connect(func() -> void: _match_session.start_match())
	_rematch_btn.pressed.connect(_on_rematch)
	_impulse_btn.pressed.connect(_debug_impulse)
	_slowmo_btn.pressed.connect(_debug_slowmo)
	leave_btn.pressed.connect(_disconnect_to_setup)
	_hosts_list.join_requested.connect(_join_discovered)
	_arena_btn.text = tr("NET_ARENA") % tr(ArenaRegistry.name_key(_host_arena))
	_arena_btn.visible = false
	_start_btn.visible = false
	_rematch_btn.visible = false


func _exit_tree() -> void:
	_teardown_net()


func _process(_delta: float) -> void:
	if _net_battle != null:
		_update_telemetry()


func _physics_process(_delta: float) -> void:
	if _net_battle == null or _net_battle.battle == null or _net_battle.battle.controller == null:
		return
	var inp: PlayerInput = _net_battle.battle.controller.current_input()
	if _net_battle.host_session != null:
		_net_battle.host_session.set_host_input(inp)
	elif _net_battle.guest_session != null:
		_net_battle.guest_session.set_local_input(inp)


func _request_and_run(action: String) -> void:
	_gate.request(action)


func _run(action: String) -> void:
	if action == "host":
		_start_host()
	else:
		_start_scan()


func _start_host() -> void:
	if link.is_advertising() and _net_battle == null:
		return  # second Host tap while advertising: never teardown/re-bind the live listener
	_teardown_net()
	var ok: Dictionary = link.host("CarWars P1", LanMatchTransport.DEFAULT_PORT)
	var my_ip: String = NetLink.local_ip_or("—")
	var via: String = "Nearby + Wi-Fi" if bool(ok["nearby"]) else "Wi-Fi"
	_status.text = tr("NET_HOSTING_WAIT") % [via, my_ip]
	_arena_btn.visible = true
	_arena_btn.text = tr("NET_ARENA") % tr(ArenaRegistry.name_key(_host_arena))
	_log_net("host_started", {"lan": ok["lan"], "nearby": ok["nearby"], "ip": my_ip})


func _start_scan() -> void:
	_teardown_net()
	var nearby_ok: bool = link.scan()
	_status.text = tr("NET_SCANNING_HOSTS") % ("Nearby + Wi-Fi" if nearby_ok else "Wi-Fi")
	_hosts_list.rebuild([])


func _join_discovered(entry: Dictionary) -> void:
	var target: Dictionary = HostFinder.join_target(entry)  # LAN preferred over Nearby (§1)
	var kind: String = str(target.get("kind", ""))
	if kind == "nearby" and link.join_nearby(str(target["ep"]), "CarWars P2"):
		_status.text = tr("NET_CONNECTING_TO") % str(entry.get("name", "Host"))
	elif kind == "lan":
		_join_lan_ip(str(target["ip"]), int(target["port"]))


func _start_manual_join() -> void:
	var ip: String = _ip_edit.text.strip_edges()
	if ip == "":
		_status.text = tr("NET_ERR_EMPTY_IP")
		return
	NetLink.save_last_ip(ip)
	_join_lan_ip(ip, LanMatchTransport.DEFAULT_PORT)


func _join_lan_ip(ip: String, port: int) -> void:
	_teardown_net()
	if link.join_lan(ip, port):
		_status.text = tr("NET_CONNECTING_TO") % ip
	else:
		_status.text = tr("NET_ERR_CONNECT") % ip


func _on_disconnected(reason: String) -> void:
	_log_net("disconnected", {"reason": reason})
	_disconnect_to_setup()
	_status.text = tr("NET_DISCONNECTED") % reason


func _on_connected(winner: MatchTransport, peer_id: String) -> void:
	_log_net("connected", {"transport": winner.transport_name(), "role": "host" if is_host else "guest", "peer": peer_id})
	_match_session = MatchSession.new()
	add_child(_match_session)
	_match_session.lobby_ready.connect(_on_lobby_ready)
	_match_session.match_starting.connect(_on_match_starting)
	_match_session.rejected.connect(_on_rejected)
	_match_session.peer_left.connect(_disconnect_to_setup)
	_match_session.rematch_ready.connect(_on_rematch_ready)
	_match_session.setup(winner, is_host, SandboxVehicles.player_vehicle, _host_arena,
		"Host" if is_host else "Guest")
	_status.text = tr("NET_HELLO_WAIT")


func _on_lobby_ready(_peer_car: String, _arena_id: String) -> void:
	_start_btn.visible = is_host
	_status.text = tr("NET_LOBBY_READY_HOST" if is_host else "NET_LOBBY_READY_GUEST")
	_log_net("lobby_ready", {"host": is_host, "arena": _match_session.arena_id})


func _on_match_starting(msg: Dictionary) -> void:
	_free_battle()
	_setup_bg.visible = false
	_setup_panel.visible = false
	_hud_bar.visible = true
	_impulse_btn.visible = is_host
	_slowmo_btn.visible = is_host
	_rematch_btn.visible = false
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
	if is_host:
		_match_session.start_match()
	else:
		_status.text = tr("NET_REMATCH_WAIT")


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


func _debug_impulse() -> void:
	if _net_battle != null and _net_battle.host_session != null:
		_net_battle.host_session.apply_external_impulse(1, DEBUG_IMPULSE, DEBUG_IMPULSE_OFFSET)


## Host-only: a real Heavy-Impact slow-mo through `SlowMoDirector` (replicated to the Guest).
func _debug_slowmo() -> void:
	if _net_battle != null and _net_battle.host_session != null:
		_net_battle.host_session.request_slow_mo()


func _update_telemetry() -> void:
	var tname: String = transport.transport_name().to_upper() if transport != null else "—"
	var hs: HostSession = _net_battle.host_session
	var gs: GuestSession = _net_battle.guest_session
	if is_host and hs != null:
		_telemetry.text = "%s HOST | snaps:%d | starv:%d" % [tname, hs.snapshots_sent, hs.input_queue.starved_ticks]
	elif gs != null:
		_telemetry.text = "%s GUEST | RTT:%dms | corr:%.2fm" % [tname, int(roundf(gs.rtt_ms)), gs.prediction.last_pos_error]
	if RealClock.now_ms() - _last_log_ms >= TELEMETRY_LOG_MS:
		_last_log_ms = RealClock.now_ms()
		_log_net("telemetry", {"text": _telemetry.text})


func _disconnect_to_setup() -> void:
	_teardown_net()
	SceneRouter.reset_runtime_state()
	_hud_bar.visible = false
	_setup_bg.visible = true
	_setup_panel.visible = true
	_rematch_btn.visible = false
	_rematch_btn.disabled = false
	_start_btn.visible = false
	_arena_btn.visible = is_host


## Back to Title: close transports now, swap a frame later (native crash 2026-12-05).
func _on_back() -> void:
	_teardown_net()
	SceneRouter.call_deferred("goto_title")


func _free_battle() -> void:
	if _net_battle != null:
		_net_battle.teardown()
		_net_battle.queue_free()
		_net_battle = null


## Session first (battle, `MatchSession`), then the transports (`NetLink.close`).
func _teardown_net() -> void:
	_free_battle()
	if _match_session != null:
		_match_session.teardown()
		_match_session.queue_free()
		_match_session = null
	link.close()


func _log_net(event: String, data: Dictionary) -> void:
	if FlightLog != null:
		FlightLog.note(FlightRecorder.Category.NET, "%s %s" % [event, JSON.stringify(data)])
