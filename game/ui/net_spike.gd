## 2P LAN driving spike screen (T-008c, specs/networking.md §1): Host or Join by IP over ENet,
## then drive both cars together on `arena:sandbox` with live RTT/state telemetry, Host debug
## buttons (`IMPULSE`, `SLOW-MO`), and clean disconnect / return to Solo.
## Public: `REF_ID`, `transport`, `sandbox`, `is_host`.
class_name NetSpike
extends Node

const REF_ID: String = "ui:net_spike"
const SANDBOX_SCENE: String = "res://arenas/sandbox/sandbox.tscn"
const LAST_IP_PATH: String = "user://last_lan_ip.txt"
const MATCH_ID: String = "lan_spike_01"
const DEBUG_IMPULSE: Vector3 = Vector3(0.0, 5.5, -12.0)
const DEBUG_SLOWMO_SCALE: float = 0.35
const DEBUG_SLOWMO_MS: int = 600

var transport: LanMatchTransport = null
var sandbox: Sandbox = null
var is_host: bool = false

var _host_session: HostSession = null
var _guest_session: GuestSession = null
var _face_cam_stream: FaceCamStream = null
var _slowmo_until_ms: int = 0
var _last_log_ms: int = 0

@onready var _arena_slot: Node = $ArenaSlot
@onready var _setup_bg: ColorRect = $UiLayer/SetupBg
@onready var _setup_panel: PanelContainer = $UiLayer/SetupPanel
@onready var _title: Label = $UiLayer/SetupPanel/Box/Title
@onready var _local_ip: Label = $UiLayer/SetupPanel/Box/LocalIp
@onready var _host_btn: Button = $UiLayer/SetupPanel/Box/HostBtn
@onready var _ip_edit: LineEdit = $UiLayer/SetupPanel/Box/IpEdit
@onready var _join_btn: Button = $UiLayer/SetupPanel/Box/JoinBtn
@onready var _status: Label = $UiLayer/SetupPanel/Box/Status
@onready var _back_btn: Button = $UiLayer/SetupPanel/Box/BackBtn
@onready var _hud_bar: HBoxContainer = $UiLayer/HudBar
@onready var _telemetry: Label = $UiLayer/HudBar/Telemetry
@onready var _impulse_btn: Button = $UiLayer/HudBar/ImpulseBtn
@onready var _slowmo_btn: Button = $UiLayer/HudBar/SlowMoBtn
@onready var _leave_btn: Button = $UiLayer/HudBar/LeaveBtn


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_title.text = tr("NET_LAN_TITLE")
	_host_btn.text = tr("NET_HOST_P1")
	_join_btn.text = tr("NET_JOIN_P2")
	_back_btn.text = tr("NET_BACK_SOLO")
	_impulse_btn.text = tr("NET_BTN_IMPULSE")
	_slowmo_btn.text = tr("NET_BTN_SLOWMO")
	_leave_btn.text = tr("NET_BTN_LEAVE")
	_ip_edit.placeholder_text = tr("NET_IP_PLACEHOLDER")
	_ip_edit.text = _load_last_ip()
	var my_ip: String = LanMatchTransport.local_ipv4()
	_local_ip.text = tr("NET_YOUR_IP") % (my_ip if my_ip != "" else "127.0.0.1")

	_host_btn.pressed.connect(_start_host)
	_join_btn.pressed.connect(_start_join)
	_back_btn.pressed.connect(_go_solo)
	_impulse_btn.pressed.connect(_trigger_impulse)
	_slowmo_btn.pressed.connect(_trigger_slowmo)
	_leave_btn.pressed.connect(_disconnect_to_setup)


func _exit_tree() -> void:
	_teardown_net()
	Engine.time_scale = 1.0


func _process(_delta: float) -> void:
	if transport != null:
		transport.poll()
	if _slowmo_until_ms > 0 and RealClock.now_ms() >= _slowmo_until_ms:
		_slowmo_until_ms = 0
		Engine.time_scale = 1.0
	if sandbox != null:
		_update_telemetry()


func _physics_process(_delta: float) -> void:
	if sandbox == null or sandbox.controller == null:
		return
	var inp: PlayerInput = sandbox.controller.current_input()
	if _host_session != null:
		_host_session.set_host_input(inp)
	elif _guest_session != null:
		_guest_session.set_local_input(inp)


func _start_host() -> void:
	_teardown_net()
	is_host = true
	transport = LanMatchTransport.new(
		Tuning.get_int("net.stall_timeout_ms"),
		Tuning.get_int("net.end_timeout_ms"),
	)
	_wire_transport()
	var err: Error = transport.host(LanMatchTransport.DEFAULT_PORT)
	if err != OK:
		_status.text = tr("NET_ERR_BIND")
		_teardown_net()
		return
	var my_ip: String = LanMatchTransport.local_ipv4()
	_status.text = tr("NET_WAITING_P2") % [my_ip if my_ip != "" else "127.0.0.1", transport.bound_port]
	_log_net("lan_host_started", {"port": transport.bound_port})


func _start_join() -> void:
	var ip: String = _ip_edit.text.strip_edges()
	if ip == "":
		_status.text = tr("NET_ERR_EMPTY_IP")
		return
	_save_last_ip(ip)
	_teardown_net()
	is_host = false
	transport = LanMatchTransport.new(
		Tuning.get_int("net.stall_timeout_ms"),
		Tuning.get_int("net.end_timeout_ms"),
	)
	_wire_transport()
	var err: Error = transport.join(ip, LanMatchTransport.DEFAULT_PORT)
	if err != OK:
		_status.text = tr("NET_ERR_CONNECT") % ip
		_teardown_net()
		return
	_status.text = tr("NET_CONNECTING_TO") % ip
	_log_net("lan_join_started", {"ip": ip, "port": LanMatchTransport.DEFAULT_PORT})


func _wire_transport() -> void:
	transport.peer_connected.connect(_on_peer_connected)
	transport.peer_disconnected.connect(_on_peer_disconnected)
	transport.fsm.state_changed.connect(_on_fsm_state_changed)


func _on_peer_connected(peer_id: String) -> void:
	_log_net("lan_connected", {"role": "host" if is_host else "guest", "peer": peer_id})
	_launch_sandbox_2p()


func _on_peer_disconnected(_peer_id: String, reason: String) -> void:
	_log_net("lan_disconnected", {"reason": reason})
	_disconnect_to_setup()
	_status.text = tr("NET_DISCONNECTED") % reason


func _on_fsm_state_changed(_from: ConnectionFsm.State, to: ConnectionFsm.State, reason: String) -> void:
	_log_net("fsm_state", {"state": ConnectionFsm.state_name(to), "reason": reason})
	if to == ConnectionFsm.State.STALLED:
		Engine.time_scale = 1.0
		_slowmo_until_ms = 0
		if sandbox != null:
			get_tree().paused = true
	elif to == ConnectionFsm.State.CONNECTED and sandbox != null:
		get_tree().paused = false


func _launch_sandbox_2p() -> void:
	_setup_bg.visible = false
	_setup_panel.visible = false
	_hud_bar.visible = true
	_impulse_btn.visible = is_host
	_slowmo_btn.visible = is_host

	sandbox = (load(SANDBOX_SCENE) as PackedScene).instantiate() as Sandbox
	sandbox.net_mode = Sandbox.NetMode.HOST if is_host else Sandbox.NetMode.GUEST
	_arena_slot.add_child(sandbox)

	var car0: ChassisPhysics = sandbox.get_car(0)
	var car1: ChassisPhysics = sandbox.get_car(1)
	if is_host:
		sandbox.set_car_driver(1, null)
		_host_session = HostSession.new()
		add_child(_host_session)
		_host_session.setup(transport, car0, car1, MATCH_ID, Authority,
			sandbox.boost_meter(0), sandbox.boost_meter(1))
	else:
		sandbox.set_car_driver(0, null)
		sandbox.set_car_driver(1, null)
		sandbox.camera.target = car1
		sandbox.camera.snap()
		sandbox.follow_audio_slot(1)
		_guest_session = GuestSession.new()
		add_child(_guest_session)
		_guest_session.setup(transport, car0, car1, MATCH_ID, Authority)

	_wire_face_cam_2p()


func _wire_face_cam_2p() -> void:
	_face_cam_stream = FaceCamStream.new()
	add_child(_face_cam_stream)
	var rtt_cb: Callable = func() -> float:
		return _guest_session.rtt_ms if _guest_session != null else 0.0
	_face_cam_stream.setup(transport, MATCH_ID, rtt_cb)
	if sandbox != null and sandbox.hud != null:
		var pip: FaceCamPip = sandbox.hud.get("face_cam") as FaceCamPip
		if pip != null:
			pip.set_opponent_available(true)
			_face_cam_stream.opponent_frame_received.connect(pip.push_opponent_frame)
	if AndroidBridge != null and not AndroidBridge.face_cam_frame.is_connected(_on_local_face_cam):
		AndroidBridge.face_cam_frame.connect(_on_local_face_cam)
	if Tuning != null and not Tuning.tuning_changed.is_connected(_on_tuning_changed):
		Tuning.tuning_changed.connect(_on_tuning_changed)


func _on_local_face_cam(jpeg_bytes: PackedByteArray) -> void:
	if _face_cam_stream == null:
		return
	var roll: float = 0.0
	if sandbox != null and sandbox.hud != null:
		var pip: FaceCamPip = sandbox.hud.get("face_cam") as FaceCamPip
		if pip != null:
			roll = pip.current_roll_deg()
	_face_cam_stream.push_local_frame(jpeg_bytes, roll)


func _on_tuning_changed(key: String, value: Variant) -> void:
	if key == "facecam.share_in_2p" and _face_cam_stream != null:
		_face_cam_stream.share_enabled = bool(value)


func _trigger_impulse() -> void:
	if _host_session != null:
		_host_session.apply_external_impulse(1, DEBUG_IMPULSE, Vector3(0.0, 4.0, 0.0))
		_log_net("debug_impulse", {"slot": 1})

func _trigger_slowmo() -> void:
	if is_host:
		Engine.time_scale = DEBUG_SLOWMO_SCALE
		_slowmo_until_ms = RealClock.now_ms() + DEBUG_SLOWMO_MS
		_log_net("debug_slowmo", {"scale": DEBUG_SLOWMO_SCALE, "ms": DEBUG_SLOWMO_MS})

func _update_telemetry() -> void:
	var st: String = ConnectionFsm.state_name(transport.fsm.state) if transport != null else "IDLE"
	if is_host and _host_session != null:
		_telemetry.text = "HOST %s | snaps:%d | starv:%d" % [st, _host_session.snapshots_sent, _host_session.input_queue.starved_ticks]
	elif _guest_session != null:
		_telemetry.text = "GUEST %s | RTT:%dms | corr:%.2fm | af:%d" % [st, int(roundf(_guest_session.rtt_ms)),
			_guest_session.prediction.last_error_m, _guest_session.prediction.authority_follow_count]
	var now: int = RealClock.now_ms()
	if now - _last_log_ms >= 2000:
		_last_log_ms = now
		_log_net("telemetry", {"text": _telemetry.text})

func _disconnect_to_setup() -> void:
	_teardown_net()
	Engine.time_scale = 1.0
	_slowmo_until_ms = 0
	get_tree().paused = false
	_hud_bar.visible = false
	_setup_bg.visible = true
	_setup_panel.visible = true

func _teardown_net() -> void:
	if AndroidBridge != null and AndroidBridge.face_cam_frame.is_connected(_on_local_face_cam):
		AndroidBridge.face_cam_frame.disconnect(_on_local_face_cam)
	if Tuning != null and Tuning.tuning_changed.is_connected(_on_tuning_changed):
		Tuning.tuning_changed.disconnect(_on_tuning_changed)
	if _face_cam_stream != null:
		_face_cam_stream.teardown(); _face_cam_stream.queue_free(); _face_cam_stream = null
	if _host_session != null:
		_host_session.teardown(); _host_session.queue_free(); _host_session = null
	if _guest_session != null:
		_guest_session.teardown(); _guest_session.queue_free(); _guest_session = null
	if sandbox != null:
		sandbox.queue_free(); sandbox = null
	if transport != null:
		transport.close(); transport = null
	Authority.is_authority = true
	Authority.local_slot = 0

func _go_solo() -> void:
	_teardown_net()
	get_tree().change_scene_to_file(SANDBOX_SCENE)

func _load_last_ip() -> String:
	return FileAccess.get_file_as_string(LAST_IP_PATH).strip_edges() if FileAccess.file_exists(LAST_IP_PATH) else ""

func _save_last_ip(ip: String) -> void:
	var f: FileAccess = FileAccess.open(LAST_IP_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(ip)

func _log_net(event: String, data: Dictionary) -> void:
	if FlightLog != null:
		FlightLog.record(FlightRecorder.Category.NET, event, data)
