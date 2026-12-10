## Guest 2P session (specs/networking.md §3, ADR 0012, ADR 0015, T-008b).
## Runs with `PROCESS_MODE_ALWAYS`. Sets `Authority.is_authority = false`, drives own car
## (`slot 1`, `PREDICTED`) with `GuestPrediction`, places opponent (`slot 0`, `PUPPET`) via
## `SnapshotInterpolator`, applies snapshots through `Authority.apply_snapshot`, delivers remote
## `combat_event`s (own-car immediate, world events at interpolation playhead), and tracks RTT
## from `last_input_seq` echoes.
## Public: `setup(...)`, `teardown()`, `set_local_input(PlayerInput)`, `prediction`, `interpolator`,
## `rtt_ms`, `last_rtt_ms`, `local_input_seq`, `snapshots_received`, `synced_time_scale`,
## `host_tick_estimate`, `world_tick()` (shared world clock, T-037).
class_name GuestSession
extends Node

signal degradation_changed(stage: int, prev_stage: int, reason: String)

const OWN_SLOT: int = 1
const REMOTE_SLOT: int = 0
const RTT_ALPHA: float = 0.2
const MAX_INPUT_RING: int = 32
## Host-tick estimate (T-037): snap when off by more than this, else pull in by `CLOCK_GAIN`/tick.
const CLOCK_SNAP_TICKS: float = 30.0
const CLOCK_GAIN: float = 0.08
const CLOCK_MAX_STEP_TICKS: float = 0.5

var match_id: String = "1"
var match_id_hash: int = 1
var apply_engine_time_scale: bool = true
var synced_time_scale: float = 1.0
var local_input_seq: int = 0
var snapshots_received: int = 0
var stale_packet_drops: int = 0
var rtt_ms: float = 0.0
var last_rtt_ms: float = 0.0
var prediction: GuestPrediction = GuestPrediction.new()
## Smoothed estimate of the Host's current `sim_tick` (shared world clock, T-037); -1 = unknown.
var host_tick_estimate: float = -1.0
var interpolator: SnapshotInterpolator = SnapshotInterpolator.new()
var degradation: LinkDegradation = LinkDegradation.new()

var _transport: MatchTransport = null
var _authority: Node = null
var _host_car: ChassisPhysics = null
var _guest_car: ChassisPhysics = null
var _local_input: PlayerInput = PlayerInput.new()
var _input_ring: Array[PlayerInput] = []
var _seq_sent_ms: Dictionary = {}  # input_seq: int -> float
var _sent_seq_order: Array[int] = []
var _delayed_events: Array[Dictionary] = []
var _last_input_send_ms: float = -1e9
var _active: bool = false
var _reader_cb: Callable = Callable()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func setup(transport: MatchTransport, host_car: ChassisPhysics, guest_car: ChassisPhysics,
		p_match_id: String = "1", authority_node: Node = null) -> void:
	teardown()
	_transport = transport
	_authority = authority_node if authority_node != null else get_node("/root/Authority")
	_host_car = host_car
	_guest_car = guest_car
	match_id = p_match_id
	match_id_hash = NetCodec.match_id_hash(match_id)
	local_input_seq = 0
	snapshots_received = 0
	stale_packet_drops = 0
	rtt_ms = 0.0
	last_rtt_ms = 0.0
	degradation.reset()
	degradation.configure_from_tuning()
	if not degradation.stage_changed.is_connected(_on_degradation_changed):
		degradation.stage_changed.connect(_on_degradation_changed)
	synced_time_scale = 1.0
	_local_input = PlayerInput.new()
	_input_ring.clear()
	_seq_sent_ms.clear()
	_sent_seq_order.clear()
	_delayed_events.clear()
	_last_input_send_ms = -1e9
	prediction.reset()
	interpolator = SnapshotInterpolator.new(
		Tuning.get_int("net.interp_buffer_ms"),
		Tuning.get_int("net.interp_max_extrap_ms"),
	)
	if _host_car != null:
		_host_car.control_mode = ChassisPhysics.ControlMode.PUPPET
	if _guest_car != null:
		_guest_car.control_mode = ChassisPhysics.ControlMode.PREDICTED

	_authority.set("is_authority", false)
	_authority.set("local_slot", OWN_SLOT)
	_authority.call("begin_match", match_id)
	_reader_cb = Callable(self, "_read_cars_snapshot")
	_authority.call("register_snapshot_reader", _reader_cb)
	host_tick_estimate = -1.0
	_authority.set("world_tick_source", world_tick)
	if _transport != null and not _transport.packet_received.is_connected(_on_packet_received):
		_transport.packet_received.connect(_on_packet_received)
	_active = true


func teardown() -> void:
	if not _active:
		return
	_active = false
	if _authority != null and _reader_cb.is_valid():
		_authority.call("unregister_snapshot_reader", _reader_cb)
	if _authority != null:
		_authority.set("world_tick_source", Callable())
	if _transport != null and _transport.packet_received.is_connected(_on_packet_received):
		_transport.packet_received.disconnect(_on_packet_received)
	if apply_engine_time_scale:
		Engine.time_scale = 1.0


func set_local_input(inp: PlayerInput) -> void:
	if inp != null:
		_local_input = inp.copy()


func _physics_process(_delta: float) -> void:
	if not _active:
		return
	if _transport != null:
		_transport.poll()
	if host_tick_estimate >= 0.0:
		host_tick_estimate += 1.0
	var now_ms: float = RealClock.now_ms()
	degradation.step(now_ms)
	interpolator.advance(now_ms)
	_flush_delayed_events()
	var playout: SnapshotState = interpolator.sample()
	var newest: SnapshotState = interpolator.newest()
	if playout != null and newest != null:
		_authority.call("apply_snapshot", playout, newest)

	# Record & apply local input for this tick (PREDICTED own car).
	local_input_seq += 1
	var inp: PlayerInput = _local_input.copy()
	if _guest_car != null:
		_guest_car.set_input(inp)
		prediction.record(local_input_seq, _guest_car.capture_state())
	_input_ring.append(inp)
	if _input_ring.size() > MAX_INPUT_RING:
		_input_ring.pop_front()
	_maybe_send_input(now_ms)


func _maybe_send_input(now_ms: float) -> void:
	if _transport == null or not _transport.is_connected_peer() or _input_ring.is_empty():
		return
	var hz: int = maxi(1, degradation.effective_rate_hz(Tuning.get_int("net.input_send_hz")))
	var interval_ms: float = 1000.0 / float(hz)
	if now_ms - _last_input_send_ms + 0.5 < interval_ms:
		return
	_last_input_send_ms = now_ms
	var count: int = mini(NetCodec.batch_size_for_hz(hz), _input_ring.size())
	var batch: Array[PlayerInput] = []
	var start: int = _input_ring.size() - count
	for i: int in range(start, _input_ring.size()):
		batch.append(_input_ring[i])
	var bytes: PackedByteArray = NetCodecInput.encode(match_id_hash, local_input_seq, batch)
	var sent: bool = _transport.send_fast(bytes)
	degradation.record_send(sent)
	if sent:
		for seq: int in range(local_input_seq - count + 1, local_input_seq + 1):
			if not _seq_sent_ms.has(seq):
				_remember_sent_seq(seq, now_ms)


func _read_cars_snapshot(playout: SnapshotState, newest: SnapshotState) -> void:
	if _host_car != null and playout.cars.size() > REMOTE_SLOT:
		var hc: SnapshotState.Car = playout.cars[REMOTE_SLOT]
		var cs: CarState = CarState.new()
		cs.position = hc.position
		cs.rotation = hc.rotation
		cs.linear_velocity = hc.linear_velocity
		cs.angular_velocity = hc.angular_velocity
		_host_car.set_puppet_state(cs)
		_host_car.boosting = playout.has_flag(REMOTE_SLOT, SnapshotState.Flag.BOOSTING)
	if _guest_car != null and newest.cars.size() > OWN_SLOT:
		_guest_car.boosting = newest.has_flag(OWN_SLOT, SnapshotState.Flag.BOOSTING)
		_guest_car.frozen_by_special = newest.has_flag(OWN_SLOT, SnapshotState.Flag.FROZEN)


func _on_packet_received(bytes: PackedByteArray, reliable: bool) -> void:
	if not _active:
		return
	var ptype: int = NetCodec.packet_type(bytes)
	if ptype == NetCodec.PacketType.SNAPSHOT:
		_handle_snapshot(bytes)
	elif reliable and ptype == NetCodec.PacketType.RELIABLE_JSON:
		var msg: Dictionary = NetCodecReliable.decode_message(bytes)
		var mtype: String = str(msg.get("type", ""))
		if mtype == NetCodecReliable.TYPE_COMBAT_EVENT:
			_handle_combat_event(NetCodecReliable.decode_combat_event(msg))
		elif mtype == NetCodecReliable.TYPE_LINK_QUALITY:
			degradation.set_peer_stage(int(msg["stage"]))


func _handle_snapshot(bytes: PackedByteArray) -> void:
	var snap: SnapshotState = NetCodecSnapshot.decode(bytes)
	if snap == null or snap.match_id_hash != match_id_hash:
		stale_packet_drops += 1
		return
	var now_ms: float = RealClock.now_ms()
	if not interpolator.push(snap, now_ms):
		stale_packet_drops += 1
		return
	snapshots_received += 1
	synced_time_scale = float(snap.time_scale_percent) / 100.0
	if apply_engine_time_scale:
		Engine.time_scale = synced_time_scale
	if _seq_sent_ms.has(snap.last_input_seq):
		var sample_rtt: float = maxf(0.0, now_ms - float(_seq_sent_ms[snap.last_input_seq]))
		last_rtt_ms = sample_rtt
		rtt_ms = sample_rtt if rtt_ms <= 0.0 else lerpf(rtt_ms, sample_rtt, RTT_ALPHA)
		degradation.record_rtt(sample_rtt)
	_discard_sent_through(snap.last_input_seq)
	_update_host_tick_estimate(snap.sim_tick)
	if _guest_car != null and snap.cars.size() > OWN_SLOT:
		prediction.reconcile(_guest_car, snap.cars[OWN_SLOT], snap.last_input_seq,
			local_input_seq, snap.time_scale_percent, now_ms, rtt_ms)


## Shared world clock for timed props (`Authority.world_tick_source` on the Guest, T-037).
func world_tick() -> float:
	return maxf(host_tick_estimate, 0.0)


## The snapshot left the Host ~RTT/2 ago and the Guest's car runs ~RTT/2 ahead of the Host, so the
## Guest's present is about one RTT past the snapshot's tick. Snaps on a big error, else eases in.
func _update_host_tick_estimate(snap_tick: int) -> void:
	var target: float = float(snap_tick) + rtt_ms * 0.001 * SnapshotInterpolator.TICKS_PER_SECOND
	var err: float = target - host_tick_estimate
	if host_tick_estimate < 0.0 or absf(err) > CLOCK_SNAP_TICKS:
		host_tick_estimate = target
	else:
		host_tick_estimate += clampf(err * CLOCK_GAIN, -CLOCK_MAX_STEP_TICKS, CLOCK_MAX_STEP_TICKS)


func _handle_combat_event(env: Dictionary) -> void:
	if env.is_empty():
		return
	if _is_immediate_event(env):
		_authority.call("deliver_remote", env)
	else:
		_delayed_events.append(env)


func _flush_delayed_events() -> void:
	if _delayed_events.is_empty() or interpolator.newest() == null:
		return
	var head: float = interpolator.playout_tick()
	var remaining: Array[Dictionary] = []
	for env: Dictionary in _delayed_events:
		if float(env["sim_tick"]) <= head:
			_authority.call("deliver_remote", env)
		else:
			remaining.append(env)
	_delayed_events = remaining


func _is_immediate_event(env: Dictionary) -> bool:
	var kind: String = str(env.get("kind", ""))
	if kind == "slow_mo_trigger":
		return true
	var data: Dictionary = env.get("data", {})
	if data.has("player_slot") and int(data["player_slot"]) == OWN_SLOT:
		return true
	if data.has("target") and int(data["target"]) == OWN_SLOT:
		return true
	return false


func _remember_sent_seq(seq: int, now_ms: float) -> void:
	_seq_sent_ms[seq] = now_ms
	_sent_seq_order.append(seq)
	while _sent_seq_order.size() > 160:
		_seq_sent_ms.erase(_sent_seq_order.pop_front())


func _discard_sent_through(ack_seq: int) -> void:
	while not _sent_seq_order.is_empty() and _sent_seq_order[0] <= ack_seq:
		_seq_sent_ms.erase(_sent_seq_order.pop_front())


func _on_degradation_changed(new_stage: int, prev_stage: int, reason: String) -> void:
	if _active and _transport != null and _transport.is_connected_peer() and reason != "peer_stage":
		_transport.send_reliable(NetCodecReliable.encode_link_quality(
			degradation.stage, degradation.rtt_p95_ms(), degradation.drop_pct()))
	if FlightLog != null:
		FlightLog.note(FlightRecorder.Category.NET, "link_degradation stage=%d prev=%d reason=%s" % [
			new_stage, prev_stage, reason])
	degradation_changed.emit(new_stage, prev_stage, reason)
