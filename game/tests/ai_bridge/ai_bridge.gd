## Local TCP JSON-lines bridge allowing external AI agents (via `tools/mcp/car_wars_mcp.py`) to
## play Car Wars against each other or run automated tests. Excluded from Android APK (`tests/*`).
## Launch: godot --headless --path game --fixed-fps 60 res://tests/ai_bridge/ai_bridge.tscn -- --port=7777
extends Node

const SANDBOX_SCENE: String = "res://arenas/sandbox/sandbox.tscn"
const AiBridgeDriver = preload("res://tests/ai_bridge/ai_bridge_driver.gd")
const AiBridgeState = preload("res://tests/ai_bridge/ai_bridge_state.gd")
const DEFAULT_PORT: int = 7777

var _server: TCPServer = TCPServer.new()
var _peer: StreamPeerTCP = null
var _rx_buf: String = ""
var _sandbox: Sandbox = null
var _drivers: Array[RefCounted] = []
var _step_mode: bool = true
var _ticks_left: int = 0
var _total_ticks: int = 0
var _pending_step_slot: int = -1
var _events_global: Array[Dictionary] = []
var _events_slot: Array = [[], []]
var _match_log: Array[String] = []
var _paused: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var port: int = DEFAULT_PORT
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--port="):
			port = int(arg.substr(7))
		elif arg == "--realtime":
			_step_mode = false
	var err: Error = _server.listen(port, "127.0.0.1")
	if err != OK:
		push_error("AiBridge: listen failed on 127.0.0.1:%d (%d)" % [port, err])
		get_tree().quit(1)
		return
	Authority.sim_event.connect(_on_sim_event)
	_spawn_sandbox("agent", "prototype", "prototype", 1337)
	print("CARWARS_AI_BRIDGE_READY port=%d mode=%s" % [port, "step" if _step_mode else "realtime"])


func _exit_tree() -> void:
	if Authority.sim_event.is_connected(_on_sim_event):
		Authority.sim_event.disconnect(_on_sim_event)
	if _peer != null:
		_peer.disconnect_from_host()
	_server.stop()


func _process(_delta: float) -> void:
	if _server.is_connection_available():
		if _peer != null:
			_peer.disconnect_from_host()
		_peer = _server.take_connection()
		_peer.set_no_delay(true)
		_rx_buf = ""
	if _peer == null:
		return
	_peer.poll()
	if _peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		_peer = null
		return
	var avail: int = _peer.get_available_bytes()
	if avail > 0:
		_rx_buf += _peer.get_utf8_string(avail)
		while true:
			var nl: int = _rx_buf.find("\n")
			if nl < 0:
				break
			var line: String = _rx_buf.substr(0, nl).strip_edges()
			_rx_buf = _rx_buf.substr(nl + 1)
			if not line.is_empty():
				_handle_line(line)


func _physics_process(_delta: float) -> void:
	if _sandbox == null or _paused:
		return
	_total_ticks += 1
	if _step_mode and _ticks_left > 0:
		_ticks_left -= 1
		if _ticks_left == 0:
			_set_sim_paused(true)
			_send({"ok": true, "state": _collect_state(_pending_step_slot)})


func _set_sim_paused(on: bool) -> void:
	_paused = on
	if _sandbox != null and is_instance_valid(_sandbox):
		_sandbox.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT


func _spawn_sandbox(opponent: String, car_p1: String, car_p2: String, match_seed: int) -> void:
	_set_sim_paused(false)
	if _sandbox != null and is_instance_valid(_sandbox):
		remove_child(_sandbox)
		_sandbox.free()
		_sandbox = null
	SandboxVehicles.player_vehicle = car_p1 if VehicleRegistry.has(car_p1) else VehicleRegistry.PROTOTYPE
	SandboxVehicles.target_vehicle = car_p2 if VehicleRegistry.has(car_p2) else VehicleRegistry.PROTOTYPE
	_sandbox = (load(SANDBOX_SCENE) as PackedScene).instantiate() as Sandbox
	add_child(_sandbox)
	_drivers = [AiBridgeDriver.new(), AiBridgeDriver.new()]
	_sandbox.set_car_driver(0, _drivers[0])
	if opponent == "agent":
		_sandbox.set_car_driver(1, _drivers[1])
	_sandbox.combat.setup(
		[_sandbox.get_car(0), _sandbox.get_car(1)],
		[_sandbox.boost_meter(0), _sandbox.boost_meter(1)],
		CombatRig.SANDBOX_PADS, match_seed)
	_sandbox.combat.set_spawn_points(_sandbox.spawn_points)
	if _sandbox.hud != null:
		_sandbox.hud.call("bind_combat", _sandbox.combat, 0)
	_total_ticks = 0
	_ticks_left = 0
	_events_global.clear()
	_events_slot = [[], []]
	_match_log.clear()
	if _step_mode:
		_set_sim_paused(true)


func _handle_line(line: String) -> void:
	var parsed: Variant = JSON.parse_string(line)
	if typeof(parsed) != TYPE_DICTIONARY:
		_send({"ok": false, "error": "invalid json"})
		return
	var req: Dictionary = parsed as Dictionary
	var cmd: String = str(req.get("cmd", ""))
	match cmd:
		"ping":
			_send({"ok": true, "version": "1", "step_mode": _step_mode})
		"reset":
			var opp: String = str(req.get("opponent", "agent"))
			var c1: String = str(req.get("car_p1", "prototype"))
			var c2: String = str(req.get("car_p2", "prototype"))
			var mseed: int = int(req.get("seed", 1337))
			_spawn_sandbox(opp, c1, c2, mseed)
			_send({"ok": true, "state": _collect_state(int(req.get("slot", -1)))})
		"set_input":
			var slot: int = int(req.get("slot", 0))
			if slot < 0 or slot >= _drivers.size():
				_send({"ok": false, "error": "invalid slot"})
				return
			_drivers[slot].apply_command(req)
			_send({"ok": true, "slot": slot})
		"step":
			var ticks: int = clampi(int(req.get("ticks", 15)), 1, 600)
			_pending_step_slot = int(req.get("slot", -1))
			_ticks_left = ticks
			_set_sim_paused(false)
		"get_state":
			_send({"ok": true, "state": _collect_state(int(req.get("slot", -1)))})
		"screenshot":
			_handle_screenshot(req)
		"set_tuning":
			var patch_str: String = JSON.stringify(req.get("patch", {}))
			var errs: PackedStringArray = Tuning.config.import_patch_json(patch_str)
			_send({"ok": errs.is_empty(), "errors": Array(errs)})
		"get_flight_log":
			var limit: int = clampi(int(req.get("limit", 30)), 1, 150)
			var lines: Array[String] = []
			for e: Dictionary in FlightLog.recorder.entries(limit):
				lines.append(FlightLog.recorder.format_line(e))
			_send({"ok": true, "lines": lines})
		"get_match_log":
			_send({"ok": true, "lines": _match_log, "count": _match_log.size()})
		"quit":
			_send({"ok": true})
			get_tree().quit(0)
		_:
			_send({"ok": false, "error": "unknown cmd: " + cmd})


func _handle_screenshot(req: Dictionary) -> void:
	if DisplayServer.get_name() == "headless":
		_send({"ok": false, "error": "screenshot requires windowed mode (render=true)"})
		return
	var cam_slot: int = clampi(int(req.get("camera_slot", 0)), 0, 1)
	if _sandbox != null and _sandbox.camera != null:
		_sandbox.camera.target = _sandbox.get_car(cam_slot)
		_sandbox.camera.snap()
	var img: Image = get_viewport().get_texture().get_image()
	if img == null:
		_send({"ok": false, "error": "viewport image unavailable"})
		return
	var png: PackedByteArray = img.save_png_to_buffer()
	_send({"ok": true, "png_base64": Marshalls.raw_to_base64(png), "w": img.get_width(), "h": img.get_height()})


func _collect_state(view_slot: int) -> Dictionary:
	var evs: Array[Dictionary] = []
	if view_slot == 0 or view_slot == 1:
		var q: Array = _events_slot[view_slot]
		for item: Variant in q:
			evs.append(item as Dictionary)
		q.clear()
	else:
		evs = _events_global.duplicate()
		_events_global.clear()
	return AiBridgeState.build(_sandbox, _total_ticks, _paused, evs, view_slot)


func _on_sim_event(kind: StringName, data: Dictionary) -> void:
	var clean: Dictionary = {}
	for k: Variant in data:
		var v: Variant = data[k]
		clean[str(k)] = AiBridgeState._vec3(v as Vector3) if v is Vector3 else v
	var ev: Dictionary = {"kind": String(kind), "data": clean}
	_events_global.append(ev)
	(_events_slot[0] as Array).append(ev)
	(_events_slot[1] as Array).append(ev)
	if _match_log.size() < 2000:
		var t_s: float = snappedf(float(_total_ticks) / 60.0, 0.01)
		_match_log.append("t=%.2fs [%s] %s" % [t_s, String(kind), JSON.stringify(clean)])


func _send(payload: Dictionary) -> void:
	if _peer == null or _peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		return
	var wire: String = JSON.stringify(payload) + "\n"
	_peer.put_data(wire.to_utf8_buffer())
