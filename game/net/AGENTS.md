# game/net

## Scope
`MatchTransport` (`Nearby`, `LAN`, `Loopback`), connection FSM, host/guest sessions,
prediction, authority-follow, interpolation, lobby (ADR 0004, ADR 0012). Multiplayer code talks
only to `MatchTransport`; net nodes use `PROCESS_MODE_ALWAYS`.

## Files
- `match_transport.gd` (`MatchTransport`) — abstract byte-only transport interface (T-008a).
- `loopback_match_transport.gd` (`LoopbackMatchTransport`) — deterministic in-memory pair with
  latency, jitter, and fast-path drop on `RealClock` (T-008a).
- `connection_fsm.gd` (`ConnectionFsm`) — transport-agnostic connection FSM with 3 s `STALLED`
  and 8 s `ENDED` liveness timers on `RealClock` (T-008a).
- `host_input_queue.gd` (`HostInputQueue`) — Host jitter queue for batched Guest inputs (T-008a).

## Public API
- `MatchTransport`: signals `peer_connected(peer_id)`, `peer_disconnected(peer_id, reason)`,
  `packet_received(bytes, reliable)`; `send_reliable`, `send_fast`, `poll`, `close`,
  `is_connected_peer`, `transport_name`.
- `LoopbackMatchTransport`: `create_pair(seed) -> [host, guest]`, `configure(lat, jit, drop)`,
  `connect_pair()`, `disconnect_pair(reason)`, `poll()`, `pending_count()`.
- `ConnectionFsm.new(stall_ms, end_ms)`: `State`, `state`, `transition(to, reason)`,
  `mark_packet_received()`, `on_transport_disconnected(reason)`, `tick()`, `reset()`,
  `state_name(s)`, `on_log`, signals `state_changed`, `invalid_transition`.
- `HostInputQueue.new(target, max, starved_neutral)`: `push_batch(newest_seq, inputs) -> int`,
  `pop_tick() -> TickResult` (`input`, `applied_seq`, `starved`, `starved_neutral`,
  `boost_presses`, `special_presses`), `depth()`, `last_applied_seq`, `reset()`, `on_log`.

## Tests
- `tests/unit/test_loopback_transport.gd`, `test_connection_fsm.gd`, `test_host_input_queue.gd`.
- `tests/sim/` (loopback, T-008b+), `tests/net_real/` (real sockets, T-008c+).
