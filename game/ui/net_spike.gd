## 2P Wireless screen (T-008c + T-009 + T-026b): 1-tap Nearby Connections + LAN UDP discovery
## (zero IP typing) plus manual IP fallback. Connects two phones onto `arena:sandbox` with live
## telemetry, Host debug buttons (`IMPULSE`, `SLOW-MO`), and 2P Face-Cam stream.
## T-013b combat sandbox: `CarBtn` cycles the player's car (`SandboxVehicles.player_vehicle`); picks
## swap as reliable `car_pick` messages, the sandbox starts on the peer's pick. The Host runs the
## Guest's weapons / Special (`HostSession.guest_input_applied`); the Guest HUD shows slot 1.
## Public: `REF_ID`, `transport`, `sandbox`, `is_host`, `peer_car`.
class_name NetSpike
extends Node

const REF_ID: String = "ui:net_spike"
const SANDBOX_SCENE: String = "res://arenas/sandbox/sandbox.tscn"
const LAST_IP_PATH: String = "user://last_lan_ip.txt"
const MATCH_ID: String = "wireless_01"
const DEBUG_IMPULSE: Vector3 = Vector3(0.0, 5.5, -12.0)
const MSG_CAR_PICK: String = "car_pick"

var transport: MatchTransport = null
var sandbox: Sandbox = null
var is_host: bool = false
var peer_car: String = ""

var _lan: LanMatchTransport = null
var _nearby: NearbyMatchTransport = null
var _lan_disc: LanDiscovery = LanDiscovery.new()
var _finder: HostFinder = HostFinder.new()
var _host_session: HostSession = null
var _guest_session: GuestSession = null
var _face_cam_stream: FaceCamStream = null
var _pending_action: String = ""
var _slowmo_until_ms: int = 0
var _last_log_ms: int = 0

@onready var _arena_slot: Node = $ArenaSlot
@onready var _setup_bg: ColorRect = $UiLayer/SetupBg
@onready var _setup_panel: PanelContainer = $UiLayer/SetupPanel
@onready var _status: Label = $UiLayer/SetupPanel/Box/Status
@onready var _hosts_list: VBoxContainer = $UiLayer/SetupPanel/Box/HostsList
@onready var _ip_edit: LineEdit = $UiLayer/SetupPanel/Box/ManualRow/IpEdit
@onready var _car_btn: Button = $UiLayer/SetupPanel/Box/CarBtn
@onready var _hud_bar: HBoxContainer = $UiLayer/HudBar
@onready var _telemetry: Label = $UiLayer/HudBar/Telemetry
@onready var _impulse_btn: Button = $UiLayer/HudBar/ImpulseBtn
@onready var _slowmo_btn: Button = $UiLayer/HudBar/SlowMoBtn


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	($UiLayer/SetupPanel/Box/Title as Label).text = tr("NET_WIRELESS_TITLE")
	var host_btn: Button = $UiLayer/SetupPanel/Box/Actions/HostBtn as Button
	var scan_btn: Button = $UiLayer/SetupPanel/Box/Actions/ScanBtn as Button
	var join_btn: Button = $UiLayer/SetupPanel/Box/ManualRow/JoinBtn as Button
	var back_btn: Button = $UiLayer/SetupPanel/Box/BackBtn as Button
	var leave_btn: Button = $UiLayer/HudBar/LeaveBtn as Button
	host_btn.text = tr("NET_HOST_P1"); scan_btn.text = tr("NET_FIND_HOSTS")
	join_btn.text = tr("NET_JOIN_IP_BTN"); back_btn.text = tr("NET_BACK_SOLO")
	_impulse_btn.text = tr("NET_BTN_IMPULSE"); _slowmo_btn.text = tr("NET_BTN_SLOWMO")
	leave_btn.text = tr("NET_BTN_LEAVE")
	_ip_edit.placeholder_text = tr("NET_IP_PLACEHOLDER")
	_ip_edit.text = FileAccess.get_file_as_string(LAST_IP_PATH).strip_edges() if FileAccess.file_exists(LAST_IP_PATH) else ""
	var my_ip: String = LanMatchTransport.local_ipv4()
	_status.text = tr("NET_READY_HINT") % (my_ip if my_ip != "" else "Nearby")
	host_btn.pressed.connect(func() -> void: _request_and_run("host"))
	scan_btn.pressed.connect(func() -> void: _request_and_run("scan"))
	join_btn.pressed.connect(_start_manual_join)
	back_btn.pressed.connect(func() -> void: _teardown_net(); get_tree().change_scene_to_file(SANDBOX_SCENE))
	_impulse_btn.pressed.connect(func() -> void:
		if _host_session != null: _host_session.apply_external_impulse(1, DEBUG_IMPULSE, Vector3(0.0, 4.0, 0.0)))
	_slowmo_btn.pressed.connect(func() -> void:
		if is_host: Engine.time_scale = 0.35; _slowmo_until_ms = RealClock.now_ms() + 600)
	leave_btn.pressed.connect(_disconnect_to_setup)
	_car_btn.pressed.connect(func() -> void: SandboxVehicles.cycle(); _show_car())
	_show_car()
	_finder.changed.connect(_rebuild_host_buttons)
	_lan_disc.host_found.connect(_finder.add_lan)
	_lan_disc.host_lost.connect(_finder.remove_lan)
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
	if sandbox != null:
		_update_telemetry()

func _physics_process(_delta: float) -> void:
	if sandbox == null or sandbox.controller == null:
		return
	var inp: PlayerInput = sandbox.controller.current_input()
	if _host_session != null: _host_session.set_host_input(inp)
	elif _guest_session != null: _guest_session.set_local_input(inp)

func _request_and_run(action: String) -> void:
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
	_teardown_net(); is_host = true
	var inst_id: String = "%08x" % (randi() & 0x7FFFFFFF)
	var s_ms: int = Tuning.get_int("net.stall_timeout_ms")
	var e_ms: int = Tuning.get_int("net.end_timeout_ms")
	_lan = LanMatchTransport.new(s_ms, e_ms)
	_lan.peer_connected.connect(func(pid: String) -> void: _on_connected(_lan, pid))
	if _lan.host(LanMatchTransport.DEFAULT_PORT) == OK:
		_lan_disc.start_advertising("CarWars P1", inst_id, _lan.bound_port)
	var nearby_ok: bool = false
	if AndroidBridge != null and AndroidBridge.is_available() and AndroidBridge.has_wireless_permissions():
		_nearby = NearbyMatchTransport.new(s_ms, e_ms)
		_nearby.peer_connected.connect(func(pid: String) -> void: _on_connected(_nearby, pid))
		_nearby.connection_error.connect(func(r: String) -> void: _status.text = "Nearby: %s" % r)
		nearby_ok = _nearby.start_advertising("CarWars P1", inst_id)
	var my_ip: String = LanMatchTransport.local_ipv4()
	_status.text = tr("NET_HOSTING_WAIT") % ["Nearby + Wi-Fi" if nearby_ok else "Wi-Fi", my_ip if my_ip != "" else "—"]
	_log_net("host_started", {"nearby": nearby_ok, "ip": my_ip})

func _start_scan() -> void:
	_teardown_net(); is_host = false; _finder.clear()
	_lan_disc.start_scanning()
	var nearby_ok: bool = false
	if AndroidBridge != null and AndroidBridge.is_available() and AndroidBridge.has_wireless_permissions():
		_nearby = NearbyMatchTransport.new(Tuning.get_int("net.stall_timeout_ms"), Tuning.get_int("net.end_timeout_ms"))
		_nearby.host_found.connect(_finder.add_nearby)
		_nearby.host_lost.connect(_finder.remove_nearby)
		_nearby.peer_connected.connect(func(pid: String) -> void: _on_connected(_nearby, pid))
		_nearby.connection_error.connect(func(r: String) -> void: _status.text = "Nearby: %s" % r)
		nearby_ok = _nearby.start_scanning()
	_status.text = tr("NET_SCANNING_HOSTS") % ("Nearby + Wi-Fi" if nearby_ok else "Wi-Fi")
	_rebuild_host_buttons([])

func _join_discovered(entry: Dictionary) -> void:
	var ep: String = str(entry.get("nearby_ep", ""))
	if ep != "" and _nearby != null:
		_lan_disc.stop()
		_status.text = tr("NET_CONNECTING_TO") % str(entry.get("name", "Host"))
		_nearby.connect_to_host(ep, "CarWars P2")
		return
	var ip: String = str(entry.get("lan_ip", ""))
	if ip != "":
		_join_lan_ip(ip, int(entry.get("lan_port", LanMatchTransport.DEFAULT_PORT)))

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
	transport.packet_received.connect(_on_pick_packet)
	transport.send_reliable(NetCodecReliable.encode_message(MSG_CAR_PICK, {"veh": SandboxVehicles.player_vehicle}))
	_status.text = tr("NET_WAITING_PICK"); _car_btn.disabled = true

func _show_car() -> void:
	_car_btn.text = tr("NET_CAR_PICK") % tr(VehicleRegistry.name_key(SandboxVehicles.player_vehicle))

func _on_pick_packet(bytes: PackedByteArray, reliable: bool) -> void:
	if sandbox != null or not reliable or NetCodec.packet_type(bytes) != NetCodec.PacketType.RELIABLE_JSON:
		return
	var msg: Dictionary = NetCodecReliable.decode_message(bytes)
	if str(msg.get("type", "")) == MSG_CAR_PICK and VehicleRegistry.ids().has(str(msg.get("veh", ""))):
		peer_car = str(msg["veh"]); _log_net("car_pick", {"mine": SandboxVehicles.player_vehicle, "peer": peer_car})
		_launch_sandbox_2p()

func _on_guest_input(inp: PlayerInput, prev: PlayerInput, dt: float) -> void:
	if sandbox != null and sandbox.combat != null and sandbox.combat.hulls[1].is_alive():
		sandbox.combat.step_slot(1, inp, prev, dt)

func _launch_sandbox_2p() -> void:
	_setup_bg.visible = false; _setup_panel.visible = false; _hud_bar.visible = true
	_impulse_btn.visible = is_host; _slowmo_btn.visible = is_host
	var solo_cars: Array[String] = [SandboxVehicles.player_vehicle, SandboxVehicles.target_vehicle]
	SandboxVehicles.player_vehicle = solo_cars[0] if is_host else peer_car
	SandboxVehicles.target_vehicle = peer_car if is_host else solo_cars[0]
	sandbox = (load(SANDBOX_SCENE) as PackedScene).instantiate() as Sandbox
	sandbox.net_mode = Sandbox.NetMode.HOST if is_host else Sandbox.NetMode.GUEST
	_arena_slot.add_child(sandbox)
	SandboxVehicles.player_vehicle = solo_cars[0]; SandboxVehicles.target_vehicle = solo_cars[1]
	var car0: ChassisPhysics = sandbox.get_car(0)
	var car1: ChassisPhysics = sandbox.get_car(1)
	if is_host:
		sandbox.set_car_driver(1, null)
		_host_session = HostSession.new(); add_child(_host_session)
		_host_session.setup(transport, car0, car1, MATCH_ID, Authority, sandbox.boost_meter(0), sandbox.boost_meter(1))
		_host_session.guest_input_applied.connect(_on_guest_input)
	else:
		sandbox.set_car_driver(0, null); sandbox.set_car_driver(1, null)
		sandbox.camera.target = car1; sandbox.camera.snap(); sandbox.follow_audio_slot(1)
		_guest_session = GuestSession.new(); add_child(_guest_session)
		_guest_session.setup(transport, car0, car1, MATCH_ID, Authority)
		sandbox.hud.call("bind_combat", sandbox.combat, 1)
	_wire_face_cam_2p()

func _wire_face_cam_2p() -> void:
	_face_cam_stream = FaceCamStream.new(); add_child(_face_cam_stream)
	_face_cam_stream.setup(transport, MATCH_ID, func() -> float:
		return _guest_session.rtt_ms if _guest_session != null else 0.0)
	var pip: FaceCamPip = sandbox.hud.get("face_cam") as FaceCamPip if sandbox != null and sandbox.hud != null else null
	if pip != null:
		pip.set_opponent_available(true)
		_face_cam_stream.opponent_frame_received.connect(pip.push_opponent_frame)
	if AndroidBridge != null and not AndroidBridge.face_cam_frame.is_connected(_on_local_face_cam):
		AndroidBridge.face_cam_frame.connect(_on_local_face_cam)
	if Tuning != null and not Tuning.tuning_changed.is_connected(_on_tuning_changed):
		Tuning.tuning_changed.connect(_on_tuning_changed)

func _on_local_face_cam(jpeg_bytes: PackedByteArray) -> void:
	if _face_cam_stream == null: return
	var pip: FaceCamPip = sandbox.hud.get("face_cam") as FaceCamPip if sandbox != null and sandbox.hud != null else null
	_face_cam_stream.push_local_frame(jpeg_bytes, pip.current_roll_deg() if pip != null else 0.0)

func _on_tuning_changed(key: String, value: Variant) -> void:
	if key == "facecam.share_in_2p" and _face_cam_stream != null:
		_face_cam_stream.share_enabled = bool(value)

func _rebuild_host_buttons(hosts: Array[Dictionary]) -> void:
	for child: Node in _hosts_list.get_children(): child.queue_free()
	if hosts.is_empty():
		var empty := Label.new()
		empty.text = tr("NET_NO_HOSTS_YET"); empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.add_theme_font_size_override("font_size", 22); _hosts_list.add_child(empty); return
	for entry: Dictionary in hosts:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 68); btn.add_theme_font_size_override("font_size", 28)
		btn.text = "%s  [%s]" % [str(entry["name"]), HostFinder.badge_for(entry)]
		btn.pressed.connect(func() -> void: _join_discovered(entry))
		_hosts_list.add_child(btn)

func _update_telemetry() -> void:
	var tname: String = transport.transport_name().to_upper() if transport != null else "—"
	if is_host and _host_session != null:
		_telemetry.text = "%s HOST | snaps:%d | starv:%d" % [tname, _host_session.snapshots_sent, _host_session.input_queue.starved_ticks]
	elif _guest_session != null:
		_telemetry.text = "%s GUEST | RTT:%dms | corr:%.2fm" % [tname, int(roundf(_guest_session.rtt_ms)), _guest_session.prediction.last_pos_error]
	if RealClock.now_ms() - _last_log_ms >= 2000:
		_last_log_ms = RealClock.now_ms(); _log_net("telemetry", {"text": _telemetry.text})

func _disconnect_to_setup() -> void:
	_teardown_net()
	Engine.time_scale = 1.0; _slowmo_until_ms = 0; get_tree().paused = false
	_hud_bar.visible = false; _setup_bg.visible = true; _setup_panel.visible = true

func _teardown_net() -> void:
	if AndroidBridge != null and AndroidBridge.face_cam_frame.is_connected(_on_local_face_cam):
		AndroidBridge.face_cam_frame.disconnect(_on_local_face_cam)
	if Tuning != null and Tuning.tuning_changed.is_connected(_on_tuning_changed):
		Tuning.tuning_changed.disconnect(_on_tuning_changed)
	if _face_cam_stream != null: _face_cam_stream.teardown(); _face_cam_stream.queue_free(); _face_cam_stream = null
	if _host_session != null: _host_session.teardown(); _host_session.queue_free(); _host_session = null
	if _guest_session != null: _guest_session.teardown(); _guest_session.queue_free(); _guest_session = null
	if sandbox != null: sandbox.queue_free(); sandbox = null
	_lan_disc.stop()
	if transport != null: transport.close(); transport = null
	if _lan != null: _lan.close(); _lan = null
	if _nearby != null: _nearby.close(); _nearby = null
	Authority.is_authority = true; Authority.local_slot = 0
	peer_car = ""; _car_btn.disabled = false

func _log_net(event: String, data: Dictionary) -> void:
	if FlightLog != null: FlightLog.note(FlightRecorder.Category.NET, "%s %s" % [event, JSON.stringify(data)])
