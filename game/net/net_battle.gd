## T-022: launches the networked Best-of-3 `BattleScene` on the Host-chosen arena from a
## `match_start` message (owner request: 2P plays on a real arena, not the sandbox). Wires the
## Host/Guest sessions (they set `Authority` roles), the Guest's net input into the Host's
## `CombatRig`, the Face-Cam stream, and forwards `match_finished`. `NetSpike` owns the lobby,
## `MatchSession` (handshake / session tuning / rematch) and this node's lifecycle.
## Co-op (T-059, `match_start.bots`): the bots drive on the Host, the Guest sees them as puppets.
## Public: `launch(parent, transport, is_host, match_start, bot_level)`, `push_local_input(input)`, `teardown()`, `battle`,
## `host_session`, `guest_session`; signal `match_finished(match_winner, host_wins, guest_wins)`.
class_name NetBattle
extends Node

signal match_finished(match_winner: int, host_wins: int, guest_wins: int)
signal degradation_changed(stage: int)

const BATTLE_SCENE: String = "res://ui/battle_scene.tscn"

var battle: BattleScene = null
var host_session: HostSession = null
var guest_session: GuestSession = null

var _transport: MatchTransport = null
var _face_cam_stream: FaceCamStream = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func launch(parent: Node, transport: MatchTransport, p_is_host: bool, msg: Dictionary,
		bot_level: int = BotBrain.Difficulty.NORMAL) -> void:
	_transport = transport
	Authority.is_authority = p_is_host
	Authority.local_slot = 0 if p_is_host else 1
	battle = (load(BATTLE_SCENE) as PackedScene).instantiate() as BattleScene
	battle.configure(str(msg["arena"]), str(msg["host_car"]), str(msg["guest_car"]),
		int(msg["seed"]), false)
	battle.is_networked = true
	battle.local_slot = Authority.local_slot
	battle.bot_vehicles = LobbyMode.bots_of(msg)
	battle.bot_difficulty = bot_level as BotBrain.Difficulty
	parent.add_child(battle)
	var car0: ChassisPhysics = battle.get_car(0)
	var car1: ChassisPhysics = battle.get_car(1)
	if p_is_host:
		battle.set_car_driver(1, null)
		host_session = HostSession.new()
		add_child(host_session)
		host_session.setup(transport, car0, car1, str(msg["match_id"]), Authority,
			battle.boost_meter(0), battle.boost_meter(1))
		host_session.guest_alive = battle.combat.hulls[1].is_alive
		for slot: int in range(Teams.PLAYERS, battle.car_count()):
			host_session.add_bot_car(battle.get_car(slot), battle.boost_meter(slot))
		host_session.guest_input_applied.connect(_on_guest_input)
		host_session.degradation_changed.connect(func(s: int, _p: int, _r: String) -> void: degradation_changed.emit(s))
	else:
		for slot: int in battle.car_count():
			battle.set_car_driver(slot, null)
		battle.camera.target = car1
		battle.camera.snap()
		battle.follow_audio(1)  # T-023: Guest engine audio follows its own car
		guest_session = GuestSession.new()
		add_child(guest_session)
		guest_session.setup(transport, car0, car1, str(msg["match_id"]), Authority)
		for slot: int in range(Teams.PLAYERS, battle.car_count()):
			guest_session.add_remote_car(slot, battle.get_car(slot))
		guest_session.degradation_changed.connect(func(s: int, _p: int, _r: String) -> void: degradation_changed.emit(s))
	battle.match_controller.start_from_net(msg)
	battle.match_controller.match_finished.connect(
		func(w: int, hw: int, gw: int) -> void: match_finished.emit(w, hw, gw))
	_wire_face_cam(str(msg["match_id"]))


## This phone's controls, every physics tick; a wreck only gets the brake.
func push_local_input(inp: PlayerInput) -> void:
	if inp == null or battle == null or battle.combat == null:
		return
	if not battle.combat.hulls[battle.local_slot].is_alive():
		inp = inp.parked()
	if host_session != null:
		host_session.set_host_input(inp)
	elif guest_session != null:
		guest_session.set_local_input(inp)


func teardown() -> void:
	if AndroidBridge != null and AndroidBridge.face_cam_frame.is_connected(_on_local_face_cam):
		AndroidBridge.face_cam_frame.disconnect(_on_local_face_cam)
	if Tuning != null and Tuning.tuning_changed.is_connected(_on_tuning_changed):
		Tuning.tuning_changed.disconnect(_on_tuning_changed)
	if _face_cam_stream != null:
		_face_cam_stream.teardown()
		_face_cam_stream.queue_free()
		_face_cam_stream = null
	if host_session != null:
		host_session.teardown()
		host_session.queue_free()
		host_session = null
	if guest_session != null:
		guest_session.teardown()
		guest_session.queue_free()
		guest_session = null
	if battle != null:
		battle.queue_free()
		battle = null
	_transport = null


func _on_guest_input(inp: PlayerInput, prev: PlayerInput, dt: float) -> void:
	if battle != null and battle.combat != null and battle.combat.hulls[1].is_alive() \
			and not battle.match_controller.is_cars_frozen():
		battle.combat.step_slot(1, inp, prev, dt)


func _wire_face_cam(match_id: String) -> void:
	_face_cam_stream = FaceCamStream.new()
	add_child(_face_cam_stream)
	_face_cam_stream.setup(_transport, match_id, func() -> float:
		return guest_session.rtt_ms if guest_session != null else 0.0)
	var pip: FaceCamPip = battle.hud.face_cam if battle != null and battle.hud != null else null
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
	var pip: FaceCamPip = battle.hud.face_cam if battle != null and battle.hud != null else null
	_face_cam_stream.push_local_frame(jpeg_bytes, pip.current_roll_deg() if pip != null else 0.0)


func active_degradation() -> LinkDegradation:
	if host_session != null:
		return host_session.degradation
	if guest_session != null:
		return guest_session.degradation
	return null


func stale_packet_drops() -> int:
	if host_session != null:
		return host_session.stale_packet_drops
	if guest_session != null:
		return guest_session.stale_packet_drops
	return 0


func _on_tuning_changed(key: String, value: Variant) -> void:
	if key == "facecam.share_in_2p" and _face_cam_stream != null:
		_face_cam_stream.share_enabled = bool(value)
