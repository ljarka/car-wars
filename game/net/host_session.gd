## Host-authoritative 2P session (specs/networking.md §3, ADR 0012, ADR 0015, T-008b).
## Runs with `PROCESS_MODE_ALWAYS`. Sets `Authority.is_authority = true`, drives the Guest car
## (`slot 1`, `AUTHORITATIVE`) from `HostInputQueue`, forwards `Authority.envelope_emitted` over
## reliable JSON, publishes `StateSnapshotPacket` at `net.snapshot_send_hz` (30 Hz real time) via
## `Authority.collect_snapshot`, tracks `external_impulse` ticks, and installs `PositionHistory`.
## Public: `setup(...)`, `teardown()`, `apply_external_impulse(slot, imp, torque)`, `request_slow_mo()`, `set_host_input`,
## `input_queue`, `position_history`, `sim_tick`, `snapshot_seq`, `snapshots_sent`, `guest_boosts_applied`,
## signal `guest_input_applied(input, prev_input, sim_delta)` (T-013b: feed `CombatRig.step_slot(1, ...)`).
class_name HostSession
extends Node

## Emitted every Host tick with the Guest input just applied to its car, so the arena can run the
## Guest's weapons / Special / weapon cycle (`CombatRig.step_slot`) from the same input.
signal guest_input_applied(input: PlayerInput, prev_input: PlayerInput, sim_delta: float)
signal degradation_changed(stage: int, prev_stage: int, reason: String)

var match_id: String = "1"
var match_id_hash: int = 1
var sim_tick: int = 0
## Shared world clock: `sim_tick`s scaled by slow-mo (`Authority.world_tick_source`, T-058).
var world_ticks: float = 0.0
var snapshot_seq: int = 0
var snapshots_sent: int = 0
var guest_boosts_applied: int = 0
var stale_packet_drops: int = 0
var input_queue: HostInputQueue = HostInputQueue.new()
var position_history: PositionHistory = PositionHistory.new()
var degradation: LinkDegradation = LinkDegradation.new()

var _transport: MatchTransport = null
var _authority: Node = null
var _cars: Array[ChassisPhysics] = []
var _boosts: Array[BoostMeter] = []
var _impulse_ticks: PackedInt32Array = PackedInt32Array([0, 0])
var _steer_visual: PackedInt32Array = PackedInt32Array([0, 0])
var _ram_callbacks: Array[Callable] = []
var _last_snapshot_ms: float = -1e9
var _active: bool = false
var _writer_cb: Callable = Callable()
var _guest_prev_input: PlayerInput = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func setup(transport: MatchTransport, host_car: ChassisPhysics, guest_car: ChassisPhysics,
		p_match_id: String = "1", authority_node: Node = null,
		host_boost: BoostMeter = null, guest_boost: BoostMeter = null) -> void:
	teardown()
	_transport = transport
	_authority = authority_node if authority_node != null else get_node("/root/Authority")
	_cars = [host_car, guest_car]
	_boosts = [
		host_boost if host_boost != null else BoostMeter.new(Tuning.config),
		guest_boost if guest_boost != null else BoostMeter.new(Tuning.config),
	]
	match_id = p_match_id
	match_id_hash = NetCodec.match_id_hash(match_id)
	sim_tick = 0
	world_ticks = 0.0
	snapshot_seq = 0
	snapshots_sent = 0
	guest_boosts_applied = 0
	stale_packet_drops = 0
	degradation.reset()
	degradation.configure_from_tuning()
	if not degradation.stage_changed.is_connected(_on_degradation_changed):
		degradation.stage_changed.connect(_on_degradation_changed)
	_guest_prev_input = null
	_impulse_ticks = PackedInt32Array([0, 0])
	_steer_visual = PackedInt32Array([0, 0])
	_ram_callbacks.clear()
	_last_snapshot_ms = -1e9
	input_queue = HostInputQueue.new(
		Tuning.get_int("net.host_input_queue_target"),
		Tuning.get_int("net.host_input_queue_max"),
		Tuning.get_int("net.input_starved_neutral_ticks"),
	)
	position_history.clear()

	for i: int in _cars.size():
		if _cars[i] != null:
			_cars[i].control_mode = ChassisPhysics.ControlMode.AUTHORITATIVE
			var ram_cb: Callable = Callable(self, "_on_car_ram").bind(i)
			_ram_callbacks.append(ram_cb)
			if not _cars[i].ram_detected.is_connected(ram_cb):
				_cars[i].ram_detected.connect(ram_cb)
			var imp_cb: Callable = Callable(self, "_on_car_impulse").bind(i)
			if not _cars[i].external_impulse_applied.is_connected(imp_cb):
				_cars[i].external_impulse_applied.connect(imp_cb)
		else:
			_ram_callbacks.append(Callable())

	_authority.set("is_authority", true)
	_authority.set("local_slot", 0)
	_authority.call("begin_match", match_id)
	_authority.set("tick_source", func() -> int: return sim_tick)
	_authority.set("world_tick_source", func() -> float: return world_ticks)
	_authority.call("set_history_provider", position_history.sample)
	_writer_cb = Callable(self, "_write_cars_snapshot")
	_authority.call("register_snapshot_writer", _writer_cb)
	if not _authority.is_connected("envelope_emitted", _on_envelope_emitted):
		_authority.connect("envelope_emitted", _on_envelope_emitted)
	if _transport != null and not _transport.packet_received.is_connected(_on_packet_received):
		_transport.packet_received.connect(_on_packet_received)
	_active = true


func teardown() -> void:
	if not _active:
		return
	_active = false
	if _authority != null:
		if _writer_cb.is_valid():
			_authority.call("unregister_snapshot_writer", _writer_cb)
		_authority.set("world_tick_source", Callable())
		if _authority.is_connected("envelope_emitted", _on_envelope_emitted):
			_authority.disconnect("envelope_emitted", _on_envelope_emitted)
	if _transport != null and _transport.packet_received.is_connected(_on_packet_received):
		_transport.packet_received.disconnect(_on_packet_received)
	for i: int in _cars.size():
		if _cars[i] == null or i >= _ram_callbacks.size():
			continue
		var ram_cb: Callable = _ram_callbacks[i]
		if ram_cb.is_valid() and _cars[i].ram_detected.is_connected(ram_cb):
			_cars[i].ram_detected.disconnect(ram_cb)
		var imp_cb: Callable = Callable(self, "_on_car_impulse").bind(i)
		if _cars[i].external_impulse_applied.is_connected(imp_cb):
			_cars[i].external_impulse_applied.disconnect(imp_cb)
	_ram_callbacks.clear()


func set_host_input(inp: PlayerInput) -> void:
	if _cars.size() > 0 and _cars[0] != null and inp != null:
		_cars[0].set_input(inp)
		_steer_visual[0] = clampi(roundi(inp.steer * 127.0), -127, 127)


## Authoritative external impulse on `slot` (knockback, launch, blast); sets `EXTERNAL_IMPULSE` flag.
func apply_external_impulse(slot: int, impulse: Vector3, torque: Vector3 = Vector3.ZERO) -> void:
	if not _active or slot < 0 or slot >= _cars.size() or _cars[slot] == null:
		return
	if not _authority.call("require", &"HostSession.apply_external_impulse"):
		return
	_cars[slot].apply_external_impulse(impulse, torque)
	_impulse_ticks[slot] = maxi(_impulse_ticks[slot], Tuning.get_int("net.impulse_flag_ticks"))



## Debug `SLOW-MO` button of the 2P debug screen: an authoritative Heavy-Impact slow-mo
## (`SlowMoDirector`, replicated to the Guest by the snapshot `time_scale_percent`).
func request_slow_mo() -> bool:
	if not _active:
		return false
	return SlowMoDirector.request(&"special", Vector3.ZERO)

func _physics_process(delta: float) -> void:
	if not _active:
		return
	if _transport != null:
		_transport.poll()
	sim_tick += 1
	world_ticks += delta * 60.0
	var now_ms: float = RealClock.now_ms()
	degradation.step(now_ms)
	_step_guest_input(delta)
	_step_boost(0, delta)
	for i: int in _cars.size():
		if _cars[i] != null:
			position_history.record(i, _cars[i].global_position, now_ms)
	_maybe_send_snapshot(now_ms)
	for i: int in _impulse_ticks.size():
		if _impulse_ticks[i] > 0:
			_impulse_ticks[i] -= 1


func _step_guest_input(delta: float) -> void:
	var res: HostInputQueue.TickResult = input_queue.pop_tick()
	if _cars.size() > 1 and _cars[1] != null:
		_cars[1].set_input(res.input)
		_steer_visual[1] = clampi(roundi(res.input.steer * 127.0), -127, 127)
		for _k: int in res.boost_presses:
			if _boosts[1].try_activate():
				guest_boosts_applied += 1
				_authority.call("emit", &"boost_activated", {"player_slot": 1})
			else:
				_authority.call("emit", &"boost_denied", {"player_slot": 1})
	_step_boost(1, delta)
	guest_input_applied.emit(res.input, _guest_prev_input, delta)
	_guest_prev_input = res.input.copy()


func _step_boost(slot: int, delta: float) -> void:
	if slot >= _cars.size() or _cars[slot] == null:
		return
	_boosts[slot].tick(delta, _cars[slot].drifting)
	_cars[slot].boosting = _boosts[slot].is_active()


func _maybe_send_snapshot(now_ms: float) -> void:
	if _transport == null or not _transport.is_connected_peer():
		return
	var hz: int = maxi(1, degradation.effective_rate_hz(Tuning.get_int("net.snapshot_send_hz")))
	var interval_ms: float = 1000.0 / float(hz)
	if now_ms - _last_snapshot_ms + 0.5 < interval_ms:
		return
	_last_snapshot_ms = now_ms
	snapshot_seq += 1
	var state: SnapshotState = SnapshotState.new()
	state.match_id_hash = match_id_hash
	state.snapshot_seq = snapshot_seq
	state.sim_tick = sim_tick
	state.last_input_seq = input_queue.last_applied_seq
	state.time_scale_percent = clampi(roundi(Engine.time_scale * 100.0), 1, 200)
	_authority.call("collect_snapshot", state)
	var proj_cap: int = degradation.effective_projectile_cap()
	if state.projectiles.size() > proj_cap:
		state.projectiles.resize(proj_cap)
	var bytes: PackedByteArray = NetCodecSnapshot.encode(state)
	var sent: bool = _transport.send_fast(bytes)
	degradation.record_send(sent)
	if sent:
		snapshots_sent += 1


func _write_cars_snapshot(state: SnapshotState) -> void:
	for i: int in mini(SnapshotState.CAR_COUNT, _cars.size()):
		var car: ChassisPhysics = _cars[i]
		if car == null:
			continue
		var cs: CarState = car.capture_state()
		var sc: SnapshotState.Car = state.cars[i]
		sc.position = cs.position
		sc.rotation = cs.rotation
		sc.linear_velocity = cs.linear_velocity
		sc.angular_velocity = cs.angular_velocity
		sc.boost_meter = clampi(roundi(_boosts[i].value), 0, 100)
		sc.steer_visual = _steer_visual[i]
		state.set_flag(i, SnapshotState.Flag.BOOSTING, car.boosting)
		state.set_flag(i, SnapshotState.Flag.DRIFTING, car.drifting)
		state.set_flag(i, SnapshotState.Flag.EXTERNAL_IMPULSE, _impulse_ticks[i] > 0)
		state.set_flag(i, SnapshotState.Flag.FROZEN, car.frozen_by_special)


func _on_packet_received(bytes: PackedByteArray, reliable: bool) -> void:
	if not _active:
		return
	var ptype: int = NetCodec.packet_type(bytes)
	if ptype == NetCodec.PacketType.INPUT:
		var dec: Dictionary = NetCodecInput.decode(bytes)
		if dec.is_empty() or int(dec["match_id_hash"]) != match_id_hash:
			stale_packet_drops += 1
			return
		var inputs: Array[PlayerInput] = []
		for item: Variant in dec["inputs"]:
			inputs.append(item as PlayerInput)
		input_queue.push_batch(int(dec["newest_seq"]), inputs)
	elif reliable and ptype == NetCodec.PacketType.RELIABLE_JSON:
		var msg: Dictionary = NetCodecReliable.decode_message(bytes)
		var mtype: String = str(msg.get("type", ""))
		if mtype == NetCodecReliable.TYPE_PING and _transport != null:
			_transport.send_reliable(NetCodecReliable.encode_pong(int(msg["seq"]), int(msg["ts_ms"])))
		elif mtype == NetCodecReliable.TYPE_LINK_QUALITY:
			degradation.set_peer_stage(int(msg["stage"]))


func _on_envelope_emitted(envelope: Dictionary) -> void:
	if not _active or _transport == null or not _transport.is_connected_peer():
		return
	var bytes: PackedByteArray = NetCodecReliable.encode_combat_event(envelope)
	if not bytes.is_empty():
		_transport.send_reliable(bytes)


func _on_car_impulse(_impulse: Vector3, slot: int) -> void:
	if slot >= 0 and slot < _impulse_ticks.size():
		_impulse_ticks[slot] = maxi(_impulse_ticks[slot], Tuning.get_int("net.impulse_flag_ticks"))


func _on_car_ram(_other: ChassisPhysics, _closing: float, _dmg: float, slot: int) -> void:
	if slot >= 0 and slot < _impulse_ticks.size():
		_impulse_ticks[slot] = maxi(_impulse_ticks[slot], Tuning.get_int("net.impulse_flag_ticks"))


func _on_degradation_changed(new_stage: int, prev_stage: int, reason: String) -> void:
	if _active and _transport != null and _transport.is_connected_peer() and reason != "peer_stage":
		_transport.send_reliable(NetCodecReliable.encode_link_quality(
			degradation.stage, degradation.rtt_p95_ms(), degradation.drop_pct()))
	if FlightLog != null:
		FlightLog.note(FlightRecorder.Category.NET, "link_degradation stage=%d prev=%d reason=%s" % [
			new_stage, prev_stage, reason])
	degradation_changed.emit(new_stage, prev_stage, reason)
