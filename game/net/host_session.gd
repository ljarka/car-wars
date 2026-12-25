## Host-authoritative 2P session (specs/networking.md §3, ADR 0012, ADR 0015, T-008b).
## Runs with `PROCESS_MODE_ALWAYS`. Sets `Authority.is_authority = true`, drives the Guest car
## (`slot 1`, `AUTHORITATIVE`) from `HostInputQueue`, forwards `Authority.envelope_emitted` over
## reliable JSON, publishes `StateSnapshotPacket` at `net.snapshot_send_hz` (30 Hz real time) via
## `Authority.collect_snapshot` and installs `PositionHistory`. Per-car state lives in `HostCars`.
## Public: `setup(...)`, `teardown()`, `apply_external_impulse(slot, imp, torque)`, `request_slow_mo()`, `set_host_input`,
## `add_bot_car(car, meter)` (co-op), `guest_alive`, `input_queue`, `position_history`, `sim_tick`, `snapshot_seq`, `snapshots_sent`, `guest_boosts_applied`,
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
## `() -> bool`: false while the Guest car is a wreck — it stops obeying the lever (co-op, T-059).
var guest_alive: Callable = Callable()
var input_queue: HostInputQueue = HostInputQueue.new()
var position_history: PositionHistory = PositionHistory.new()
var degradation: LinkDegradation = LinkDegradation.new()

var _transport: MatchTransport = null
var _authority: Node = null
var _cars: HostCars = HostCars.new()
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
	_cars.add(host_car, host_boost)
	_cars.add(guest_car, guest_boost)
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
	_last_snapshot_ms = -1e9
	input_queue = HostInputQueue.new(
		Tuning.get_int("net.host_input_queue_target"),
		Tuning.get_int("net.host_input_queue_max"),
		Tuning.get_int("net.input_starved_neutral_ticks"),
	)
	position_history.clear()

	_authority.set("is_authority", true)
	_authority.set("local_slot", 0)
	_authority.call("begin_match", match_id)
	_authority.set("tick_source", func() -> int: return sim_tick)
	_authority.set("world_tick_source", func() -> float: return world_ticks)
	_authority.call("set_history_provider", position_history.sample)
	_writer_cb = _cars.write_snapshot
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
	_cars.clear()


## Co-op (T-059): the next slot is a bot car simulated on this phone, replicated like the others.
func add_bot_car(car: ChassisPhysics, meter: BoostMeter) -> void:
	_cars.add(car, meter)


func set_host_input(inp: PlayerInput) -> void:
	if _cars.get_car(0) != null and inp != null:
		_cars.get_car(0).set_input(inp)
		_cars.set_steer(0, inp.steer)


## Authoritative external impulse on `slot` (knockback, launch, blast); sets `EXTERNAL_IMPULSE` flag.
func apply_external_impulse(slot: int, impulse: Vector3, torque: Vector3 = Vector3.ZERO) -> void:
	if not _active or _cars.get_car(slot) == null:
		return
	if not _authority.call("require", &"HostSession.apply_external_impulse"):
		return
	_cars.get_car(slot).apply_external_impulse(impulse, torque)
	_cars.flag_impulse(slot)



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
	_cars.step_boost(0, delta)
	_cars.record(position_history, now_ms)
	_maybe_send_snapshot(now_ms)
	_cars.end_tick()


func _step_guest_input(delta: float) -> void:
	var res: HostInputQueue.TickResult = input_queue.pop_tick()
	var car: ChassisPhysics = _cars.get_car(1)
	if car != null:
		var alive: bool = not guest_alive.is_valid() or bool(guest_alive.call())
		if not alive:
			res.input = res.input.parked()
		car.set_input(res.input)
		_cars.set_steer(1, res.input.steer)
		for _k: int in (res.boost_presses if alive else 0):
			if _cars.boost(1).try_activate():
				guest_boosts_applied += 1
				_authority.call("emit", &"boost_activated", {"player_slot": 1})
			else:
				_authority.call("emit", &"boost_denied", {"player_slot": 1})
	_cars.step_boost(1, delta)
	guest_input_applied.emit(res.input, _guest_prev_input, delta)
	_guest_prev_input = res.input.copy()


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
	state.resize_cars(_cars.size())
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


func _on_degradation_changed(new_stage: int, prev_stage: int, reason: String) -> void:
	if _active and _transport != null and _transport.is_connected_peer() and reason != "peer_stage":
		_transport.send_reliable(NetCodecReliable.encode_link_quality(
			degradation.stage, degradation.rtt_p95_ms(), degradation.drop_pct()))
	if FlightLog != null:
		FlightLog.note(FlightRecorder.Category.NET, "link_degradation stage=%d prev=%d reason=%s" % [
			new_stage, prev_stage, reason])
	degradation_changed.emit(new_stage, prev_stage, reason)
