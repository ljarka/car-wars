## Autoload `Authority` (ADR 0015): who may mutate gameplay state, the sim event bus, and the
## snapshot replication hooks `game/net/` calls (specs/networking.md §4.1/§4.2).
## Solo and Host: `is_authority = true`; Guest: `false`. Every gameplay mutation API starts with
## `if not Authority.require(&"api_name"): return` and announces its result with `emit`.
## Presentation (VFX/SFX/haptics/HUD/FlightLog) listens to `sim_event` only.
## Public: `is_authority`, `local_slot`, `match_id`, `event_seq`, `tick_source`, `world_tick_source`,
## `has_world_clock()`, `world_tick()`,
## signals `sim_event(kind, data)`, `envelope_emitted(envelope)`, `stale_event_dropped(envelope)`;
## `begin_match(id)`, `emit(kind, data) -> bool`, `deliver_remote(wire_envelope) -> bool`,
## `require(api) -> bool`, `register/unregister_snapshot_writer/reader(callable)`,
## `collect_snapshot(state) -> int`, `apply_snapshot(playout, newest) -> int`,
## `set_position_source(slot, callable)`, `set_history_provider(callable)`,
## `rewound_position(slot, ms) -> Vector3`, `reset()`.
extends Node

## Normalized, validated event (local emit on Solo/Host, `deliver_remote` on Guest).
signal sim_event(kind: StringName, data: Dictionary)
## Host side: the full envelope of every local `emit` (forwarded as a reliable `combat_event`).
signal envelope_emitted(envelope: Dictionary)
## Guest side: a received event with a foreign `match_id`, an already delivered `event_seq`, or
## one older than `REMOTE_SEQ_WINDOW` behind the newest was dropped.
signal stale_event_dropped(envelope: Dictionary)

## Guest presents own-car events immediately and world events at the interpolation playhead, so
## remote events may legitimately arrive out of `event_seq` order (T-010): dedup within a window.
const REMOTE_SEQ_WINDOW: int = 256

var is_authority: bool = true
var local_slot: int = 0
var match_id: String = ""
var event_seq: int = 0
## `() -> int`: sim tick stamped on emitted envelopes.
var tick_source: Callable = _physics_tick
## `() -> float`: shared 2P world clock in sim ticks, slowed by slow-mo, for timed props (`CarLift`,
## `Train`). Host: `HostSession.world_ticks`; Guest: its `WorldClock` estimate. Unset in Solo.
var world_tick_source: Callable = Callable()

var _last_remote_seq: int = -1
var _seen_remote_seqs: Dictionary = {}  # event_seq -> true, pruned to REMOTE_SEQ_WINDOW
var _writers: Array[Callable] = []
var _readers: Array[Callable] = []
var _position_sources: Dictionary = {}
var _history_provider: Callable = Callable()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


## Starts a new match id: resets `event_seq` and the stale-event filter.
func begin_match(id: String) -> void:
	match_id = id
	event_seq = 0
	_last_remote_seq = -1
	_seen_remote_seqs.clear()


## Authority only. Normalizes `data`, validates it (debug builds), stamps an envelope and emits.
func emit(kind: StringName, data: Dictionary) -> bool:
	if not require(&"Authority.emit"):
		return false
	var normalized: Dictionary = SimEventSchema.normalize(kind, data)
	if not _valid(kind, normalized):
		return false
	event_seq += 1
	envelope_emitted.emit(SimEventSchema.make_envelope(match_id, event_seq, tick_source.call(),
		kind, normalized))
	sim_event.emit(kind, normalized)
	return true


## Guest: re-emits an event received over the network (parsed JSON). Stale events are dropped.
func deliver_remote(wire_envelope: Dictionary) -> bool:
	var envelope: Dictionary = SimEventSchema.parse_envelope(wire_envelope)
	if envelope.is_empty():
		push_warning("Authority: malformed sim event envelope dropped")
		return false
	var seq: int = envelope["event_seq"]
	if envelope["match_id"] != match_id or _seen_remote_seqs.has(seq) \
			or seq <= _last_remote_seq - REMOTE_SEQ_WINDOW:
		stale_event_dropped.emit(envelope)
		return false
	var kind: StringName = StringName(envelope["kind"])
	if not _valid(kind, envelope["data"]):
		return false
	_seen_remote_seqs[seq] = true
	if seq > _last_remote_seq:
		_last_remote_seq = seq
		for old: Variant in _seen_remote_seqs.keys():
			if int(old) <= _last_remote_seq - REMOTE_SEQ_WINDOW:
				_seen_remote_seqs.erase(old)
	sim_event.emit(kind, envelope["data"])
	return true


## Guard for mutation APIs: asserts in debug builds, returns false (caller early-returns) on Guest.
func require(api: StringName) -> bool:
	assert(is_authority, "%s called without authority (Guest)" % api)
	return is_authority


func register_snapshot_writer(writer: Callable) -> void:
	if not _writers.has(writer):
		_writers.append(writer)


func unregister_snapshot_writer(writer: Callable) -> void:
	_writers.erase(writer)


func register_snapshot_reader(reader: Callable) -> void:
	if not _readers.has(reader):
		_readers.append(reader)


func unregister_snapshot_reader(reader: Callable) -> void:
	_readers.erase(reader)


## Host: runs every writer (registration order) on `state`. Returns how many ran.
func collect_snapshot(state: SnapshotState) -> int:
	_prune(_writers)
	for writer: Callable in _writers:
		writer.call(state)
	return _writers.size()


## Guest: runs every reader with the interpolated playout state and the newest raw state.
func apply_snapshot(playout: SnapshotState, newest: SnapshotState) -> int:
	_prune(_readers)
	for reader: Callable in _readers:
		reader.call(playout, newest)
	return _readers.size()


## `() -> Vector3` current position of the car in `slot` (fallback for `rewound_position`).
func set_position_source(slot: int, source: Callable) -> void:
	_position_sources[slot] = source


## `(slot: int, ms: float) -> Vector3`, installed by `host_session` (T-008b).
func set_history_provider(provider: Callable) -> void:
	_history_provider = provider


## Position of `slot` `ms` milliseconds ago (lag compensation); the current position until a
## history provider is installed.
func rewound_position(slot: int, ms: float) -> Vector3:
	if _history_provider.is_valid():
		return _history_provider.call(slot, ms)
	var source: Callable = _position_sources.get(slot, Callable())
	return source.call() if source.is_valid() else Vector3.ZERO


## True while a 2P session provides the shared world clock (`world_tick_source`).
func has_world_clock() -> bool:
	return world_tick_source.is_valid()


## Shared world clock in sim ticks (2P); falls back to `tick_source` in Solo.
func world_tick() -> float:
	if world_tick_source.is_valid():
		return float(world_tick_source.call())
	return float(tick_source.call())


## Back to Solo defaults with no hooks (tests, leaving a session).
func reset() -> void:
	is_authority = true
	local_slot = 0
	tick_source = _physics_tick
	world_tick_source = Callable()
	begin_match("")
	_writers.clear()
	_readers.clear()
	_position_sources.clear()
	_history_provider = Callable()


func _valid(kind: StringName, data: Dictionary) -> bool:
	var errors: PackedStringArray = SimEventSchema.validate(kind, data)
	if errors.is_empty():
		return true
	if OS.is_debug_build():
		push_error("Authority: invalid sim event: %s" % "; ".join(errors))
	else:
		push_warning("Authority: invalid sim event dropped: %s" % "; ".join(errors))
	return false


func _prune(hooks: Array[Callable]) -> void:
	for i: int in range(hooks.size() - 1, -1, -1):
		if not hooks[i].is_valid():
			hooks.remove_at(i)


func _physics_tick() -> int:
	return Engine.get_physics_frames()
