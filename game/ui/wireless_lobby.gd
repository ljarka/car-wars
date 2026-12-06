## T-023 Shared 2P Lobby (`ui:lobby.nearby`, specs/networking.md §1–§2): the player-facing
## replacement for the T-008c debug spike. 1-tap Host / Join (deduped Nearby + LAN list, join by
## IP). Cars and arena are picked on the SAME screens as solo (Garage → Arena Select, owner
## request) and shown here read-only with P1/P2 paint; both READY → Nearby bandwidth gate
## ("Optimizing connection…") → `MatchSession.auto_start` → `NetBattle` Best-of-3 → Rematch / Leave.
## Public: `REF_ID`, `transport`, `is_host`, `host_port` (LAN listen port; tests force a failure).
class_name WirelessLobby
extends Node

const REF_ID: String = "ui:lobby.nearby"

var transport: MatchTransport = null
var is_host: bool = false
var host_port: int = LanMatchTransport.DEFAULT_PORT

var _lan: LanMatchTransport = null
var _nearby: NearbyMatchTransport = null
var _lan_disc: LanDiscovery = LanDiscovery.new()
var _finder: HostFinder = HostFinder.new()
var _ms: MatchSession = null
var _net_battle: NetBattle = null
var _local_car: String = VehicleRegistry.CRUSHER
var _host_arena: String = ArenaRegistry.DESERT_CANYON
var _nickname: String = "Player"
var _lan_failed: Dictionary = {}  # host instance id -> true: its LAN join failed, next tap uses Nearby

@onready var _arena_slot: Node = $ArenaSlot
@onready var _setup_bg: ColorRect = $UiLayer/SetupBg
@onready var _join: LobbyJoinPanel = $UiLayer/JoinPanel
@onready var _lobby_panel: PanelContainer = $UiLayer/LobbyPanel
@onready var _lobby_status: Label = $UiLayer/LobbyPanel/Box/LobbyStatus
@onready var _p1_picker: LobbyCarPicker = $UiLayer/LobbyPanel/Box/CarsRow/P1Picker
@onready var _p2_picker: LobbyCarPicker = $UiLayer/LobbyPanel/Box/CarsRow/P2Picker
@onready var _arena_btn: Button = $UiLayer/LobbyPanel/Box/ArenaBtn
@onready var _ready_btn: Button = $UiLayer/LobbyPanel/Box/ReadyBtn
@onready var _hud_bar: HBoxContainer = $UiLayer/HudBar
@onready var _match_status: Label = $UiLayer/HudBar/MatchStatus
@onready var _rematch_btn: Button = $UiLayer/HudBar/RematchBtn


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if SceneRouter != null and SceneRouter.profile != null:
		_nickname = SceneRouter.profile.nickname
	if VehicleRegistry.has(SceneRouter.selected_car if SceneRouter != null else ""):
		_local_car = SceneRouter.selected_car
	_host_arena = SceneRouter.selected_arena if SceneRouter != null else ArenaRegistry.DESERT_CANYON
	($UiLayer/LobbyPanel/Box/LobbyTitle as Label).text = tr("LOBBY_TITLE")
	_p1_picker.configure("LOBBY_P1", 0, false)
	_p2_picker.configure("LOBBY_P2", 1, false)
	_p1_picker.set_car(_local_car)
	_p2_picker.set_car("")
	_ready_btn.pressed.connect(_toggle_ready)
	($UiLayer/LobbyPanel/Box/LobbyLeaveBtn as Button).text = tr("NET_BTN_LEAVE")
	($UiLayer/LobbyPanel/Box/LobbyLeaveBtn as Button).pressed.connect(_leave_lobby)
	_rematch_btn.text = tr("NET_REMATCH")
	_rematch_btn.pressed.connect(_on_rematch)
	($UiLayer/HudBar/LeaveBtn as Button).text = tr("NET_BTN_LEAVE")
	($UiLayer/HudBar/LeaveBtn as Button).pressed.connect(_disconnect_to_setup)
	_join.host_requested.connect(_start_host)
	_join.scan_requested.connect(_start_scan)
	_join.join_entry_requested.connect(_join_discovered)
	_join.join_ip_requested.connect(func(ip: String) -> void: _join_lan_ip(ip, LanMatchTransport.DEFAULT_PORT))
	# Swap a frame later: transport close settles before the node leaves the tree (crash 2026-12-05).
	_join.back_requested.connect(func() -> void: _teardown_net(); SceneRouter.call_deferred("goto_title"))
	_finder.changed.connect(_join.update_hosts)
	_lan_disc.host_found.connect(_finder.add_lan)
	_lan_disc.host_lost.connect(_finder.remove_lan)
	_join.set_status(tr("NET_READY_HINT") % _my_ip())
	_show_setup()


func _exit_tree() -> void:
	_teardown_net()
	Engine.time_scale = 1.0


func _process(_delta: float) -> void:
	if transport != null:
		transport.poll()
	else:
		if _lan != null: _lan.poll()
		if _nearby != null: _nearby.poll()
		_lan_disc.poll()


func _physics_process(_delta: float) -> void:
	if _net_battle == null or _net_battle.battle == null or _net_battle.battle.controller == null:
		return
	var inp: PlayerInput = _net_battle.battle.controller.current_input()
	if _net_battle.host_session != null: _net_battle.host_session.set_host_input(inp)
	elif _net_battle.guest_session != null: _net_battle.guest_session.set_local_input(inp)


func _my_ip() -> String:
	var ip: String = LanMatchTransport.local_ipv4()
	return ip if ip != "" else "—"


func _start_host() -> void:
	# Second Host tap while advertising is a no-op (owner crash report 2026-12-05).
	if is_host and transport == null and _net_battle == null and _lan != null and _lan.fsm.state == ConnectionFsm.State.ADVERTISING:
		return
	_teardown_net(); is_host = true
	var inst_id: String = "%08x" % (randi() & 0x7FFFFFFF)
	var s_ms: int = Tuning.get_int("net.stall_timeout_ms")
	var e_ms: int = Tuning.get_int("net.end_timeout_ms")
	_lan = LanMatchTransport.new(s_ms, e_ms)
	_lan.peer_connected.connect(func(pid: String) -> void: _on_connected(_lan, pid))
	var lan_ok: bool = _lan.host(host_port) == OK
	if lan_ok: _lan_disc.start_advertising(_nickname, inst_id, _lan.bound_port)
	var nearby_ok: bool = _make_nearby(s_ms, e_ms, inst_id)
	_log_net("host_started", {"lan": lan_ok, "nearby": nearby_ok, "ip": _my_ip()})
	if lan_ok or nearby_ok: _show_lobby(); return
	# Nothing can accept a Guest (port busy, no Nearby): say so instead of an endless waiting lobby.
	_teardown_net(); is_host = false; _show_setup(); _join.set_status(tr("LOBBY_HOST_FAILED"))


func _start_scan() -> void:
	_teardown_net(); is_host = false; _finder.clear()
	_lan_disc.start_scanning()
	var nearby_ok: bool = _make_nearby(Tuning.get_int("net.stall_timeout_ms"), Tuning.get_int("net.end_timeout_ms"), "")
	_join.set_scanning(true)
	_join.set_status(tr("NET_SCANNING_HOSTS") % ("Nearby + Wi-Fi" if nearby_ok else "Wi-Fi"))
	_show_setup()


## Shared Nearby transport factory: `inst_id` non-empty = advertising (Host), empty = scanning.
func _make_nearby(s_ms: int, e_ms: int, inst_id: String) -> bool:
	if AndroidBridge == null or not AndroidBridge.is_available() or not AndroidBridge.has_wireless_permissions():
		return false
	_nearby = NearbyMatchTransport.new(s_ms, e_ms)
	_nearby.peer_connected.connect(func(pid: String) -> void: _on_connected(_nearby, pid))
	_nearby.connection_error.connect(func(r: String) -> void: _join.set_status("Nearby: %s" % r))
	if inst_id != "":
		return _nearby.start_advertising(_nickname, inst_id)
	_nearby.host_found.connect(_finder.add_nearby)
	_nearby.host_lost.connect(_finder.remove_nearby)
	return _nearby.start_scanning()


func _join_discovered(entry: Dictionary) -> void:
	# LAN preferred over Nearby (§1), unless LAN already failed for this Host (e.g. AP isolation).
	var host_id: String = str(entry.get("id", ""))
	var target: Dictionary = HostFinder.join_target(entry, _lan_failed.has(host_id))
	if str(target.get("kind", "")) == "nearby" and _nearby != null:
		_lan_disc.stop()
		_join.set_status(tr("NET_CONNECTING_TO") % str(entry.get("name", "Host")))
		_nearby.connect_to_host(str(target["ep"]), _nickname)
	elif str(target.get("kind", "")) == "lan":
		_join_lan_ip(str(target["ip"]), int(target["port"]), host_id)


## `from_host_id` non-empty = 1-tap join from the discovered list: on failure the scan restarts
## (the list was torn down) and that Host's next tap goes over Nearby when it has a Nearby badge.
func _join_lan_ip(ip: String, port: int, from_host_id: String = "") -> void:
	_teardown_net(); is_host = false
	_lan = LanMatchTransport.new(Tuning.get_int("net.stall_timeout_ms"), Tuning.get_int("net.end_timeout_ms"))
	var lan: LanMatchTransport = _lan
	lan.peer_connected.connect(func(pid: String) -> void: _on_connected(lan, pid))
	lan.connection_failed.connect(_on_join_failed.bind(lan, ip, from_host_id), CONNECT_DEFERRED)
	if lan.join(ip, port) != OK:
		_join.set_status(tr("NET_ERR_CONNECT") % ip); _teardown_net(); return
	_join.set_status(tr("NET_CONNECTING_TO") % ip)


func _on_join_failed(reason: String, lan: LanMatchTransport, ip: String, from_host_id: String) -> void:
	if _lan != lan or transport != null: return  # stale: the player already moved on
	_log_net("join_failed", {"ip": ip, "reason": reason}); _lan = null
	if from_host_id != "": _lan_failed[from_host_id] = true; _start_scan()
	_join.set_status(tr("NET_ERR_CONNECT") % ip)


func _on_connected(winner: MatchTransport, peer_id: String) -> void:
	if transport != null: return
	transport = winner
	_lan_disc.stop()  # Host stops advertising on BOTH transports at the first peer (§1)
	_join.set_scanning(false)
	if _lan != null and _lan != winner: _lan.close(); _lan = null
	if _nearby != null and _nearby != winner: _nearby.close(); _nearby = null
	transport.peer_disconnected.connect(func(_id: String, r: String) -> void:
		_log_net("disconnected", {"reason": r}); _disconnect_to_setup(); _join.set_status(tr("NET_DISCONNECTED") % r))
	_log_net("connected", {"transport": transport.transport_name(), "role": "host" if is_host else "guest", "peer": peer_id})
	_ms = MatchSession.new()
	add_child(_ms)
	_ms.auto_start = true
	_ms.lobby_ready.connect(func(_c: String, _a: String) -> void: _refresh_lobby())
	_ms.lobby_changed.connect(_refresh_lobby)
	_ms.match_starting.connect(_on_match_starting)
	_ms.rejected.connect(_on_rejected)
	_ms.peer_left.connect(_on_peer_left)
	_ms.rematch_ready.connect(func() -> void: _match_status.text = tr("NET_REMATCH_WAIT"))
	_ms.setup(transport, is_host, _local_car, _host_arena, _nickname)
	(_p1_picker if is_host else _p2_picker).set_car(_local_car)
	_show_lobby()


func _toggle_ready() -> void:
	if _ms != null:
		_ms.set_ready(not (_ms.host_ready if is_host else _ms.guest_ready))


func _refresh_lobby() -> void:
	if _ms == null:
		# Fresh lobby: own car in own slot, peer slot empty (no leftovers from a previous session).
		(_p1_picker if is_host else _p2_picker).set_car(_local_car)
		(_p2_picker if is_host else _p1_picker).set_car("")
		_lobby_status.text = tr("LOBBY_WAIT_PEER")
		_arena_btn.text = tr("NET_ARENA") % tr(ArenaRegistry.name_key(_host_arena))
		_arena_btn.visible = true
		_arena_btn.disabled = true
		_ready_btn.visible = false
		return
	var peer_car: String = _ms.peer_car
	(_p2_picker if is_host else _p1_picker).set_car(peer_car)
	_arena_btn.text = tr("NET_ARENA") % tr(ArenaRegistry.name_key(_ms.arena_id))
	_arena_btn.visible = true
	_arena_btn.disabled = true  # arena picked on the Arena Select screen (host's wins)
	_ready_btn.visible = true
	var local_ready: bool = _ms.host_ready if is_host else _ms.guest_ready
	_ready_btn.text = tr("LOBBY_READY_SET") if local_ready else tr("LOBBY_READY")
	_ready_btn.disabled = not _ms.lobby_complete
	if not _ms.lobby_complete:
		_lobby_status.text = tr("NET_HELLO_WAIT")
	elif _ms.optimizing or _ms.peer_optimizing:
		_lobby_status.text = tr("LOBBY_OPTIMIZING")
	elif local_ready:
		_lobby_status.text = tr("LOBBY_WAIT_PEER_READY")
	else:
		_lobby_status.text = tr("LOBBY_WAIT_READY")


func _on_match_starting(msg: Dictionary) -> void:
	if _net_battle != null:
		_net_battle.teardown(); _net_battle.queue_free(); _net_battle = null
	_setup_bg.visible = false; _join.visible = false; _lobby_panel.visible = false
	_hud_bar.visible = true; _rematch_btn.visible = false; _rematch_btn.disabled = false
	_net_battle = NetBattle.new()
	add_child(_net_battle)
	_net_battle.match_finished.connect(func(_w: int, _hw: int, _gw: int) -> void:
		_rematch_btn.visible = true; _match_status.text = tr("NET_MATCH_OVER"))
	_net_battle.launch(_arena_slot, transport, is_host, msg)
	_log_net("match_start", {"match_id": str(msg["match_id"]), "arena": str(msg["arena"]), "host": is_host})


func _on_rematch() -> void:
	_rematch_btn.disabled = true
	_match_status.text = tr("NET_REMATCH_WAIT")
	if _ms != null:
		_ms.vote_rematch()


func _on_rejected(reason: String) -> void:
	var key: String = "LOBBY_REJECT_SESSION" if reason == "incompatible_session_tuning" else ("NET_REJECT_FULL" if reason == "lobby_full" else "LOBBY_REJECT_UPDATE")
	_log_net("rejected", {"reason": reason})
	_disconnect_to_setup()
	_join.set_status(tr(key))


func _on_peer_left() -> void:
	_disconnect_to_setup()
	_join.set_status(tr("LOBBY_PEER_LEFT"))


func _leave_lobby() -> void:
	if transport != null:
		transport.send_reliable(NetCodecReliable.encode_message(NetCodecReliable.TYPE_LEAVE_LOBBY))
	_disconnect_to_setup()


func _disconnect_to_setup() -> void:
	_teardown_net()
	Engine.time_scale = 1.0; get_tree().paused = false
	_show_setup()


func _show_setup() -> void:
	_setup_bg.visible = true; _join.visible = true
	_lobby_panel.visible = false; _hud_bar.visible = false
	_finder.clear()


func _show_lobby() -> void:
	_setup_bg.visible = true; _join.visible = false
	_lobby_panel.visible = true; _hud_bar.visible = false
	_refresh_lobby()


func _teardown_net() -> void:
	if _net_battle != null: _net_battle.teardown(); _net_battle.queue_free(); _net_battle = null
	if _ms != null: _ms.teardown(); _ms.queue_free(); _ms = null
	_lan_disc.stop()
	if transport != null: transport.close(); transport = null
	if _lan != null: _lan.close(); _lan = null
	if _nearby != null: _nearby.close(); _nearby = null
	Authority.is_authority = true; Authority.local_slot = 0


func _log_net(event: String, data: Dictionary) -> void:
	if FlightLog != null: FlightLog.note(FlightRecorder.Category.NET, "%s %s" % [event, JSON.stringify(data)])