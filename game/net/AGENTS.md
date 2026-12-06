# game/net

## Scope
`MatchTransport` (`Nearby`, `LAN`, `Loopback`), connection FSM, host/guest sessions,
prediction, authority-follow, interpolation, lobby (ADR 0004, ADR 0012). Multiplayer code talks
only to `MatchTransport`; net nodes use `PROCESS_MODE_ALWAYS`.

## Files
- `match_transport.gd`, `loopback_match_transport.gd`, `lan_match_transport.gd` (+`connection_failed`),
  `nearby_match_transport.gd`, `lan_discovery.gd` (UDP 47777), `host_finder.gd` (LAN-first, `skip_lan`).
- `connection_fsm.gd` (`ConnectionFsm`), `host_input_queue.gd` (`HostInputQueue`) — FSM + Host
  jitter queue (T-008a).
- `host_session.gd` (`HostSession`), `guest_session.gd` (`GuestSession`) — authoritative Host
  (30 Hz snapshots, event forwarding, `apply_external_impulse`; any chassis impulse sets the
  `EXTERNAL_IMPULSE` flag) & Guest sessions (T-008b).
- `guest_prediction.gd` (`GuestPrediction`), `snapshot_interpolator.gd` (`SnapshotInterpolator`),
  `position_history.gd` (`PositionHistory`) — prediction/authority-follow, 100 ms playout, rewind.
- `face_cam_stream.gd` (`FaceCamStream`) — low-priority 2P Face-Cam stream + adaptive FPS (T-026b).
- `match_session.gd` (`MatchSession`, T-022/T-023) — handshake, Host arena, session tuning, rematch;
  T-023: `set_car`/`set_ready`, `auto_start` + `lobby_gate.gd` (`LobbyGate`) Nearby bandwidth gate.
- `net_battle.gd` (`NetBattle`, T-022) — launches the networked Best-of-3 `BattleScene` on the Host
  arena from `match_start`, wires Host/Guest sessions + Guest input + Face-Cam; `match_finished`.

## Public API
- `MatchTransport`: signals `peer_connected`, `peer_disconnected`, `packet_received`;
  `send_reliable`, `send_fast`, `poll`, `close`, `is_connected_peer`, `transport_name`.
- `LoopbackMatchTransport`: `create_pair(seed) -> Array[MatchTransport]`, `configure(lat, jit, drop)`, `connect_pair()`,
  `disconnect_pair(reason)`, `poll()`, `pending_count()`.
- `ConnectionFsm`: `State`, `transition`, `mark_packet_received`, `on_transport_disconnected`,
  `tick`, `reset`, `state_name`, `on_log`.
- `HostInputQueue`: `push_batch(newest_seq, inputs)`, `pop_tick() -> TickResult`, `depth`, `reset`.
- `HostSession`: `setup(transport, host_car, guest_car, match_id, auth, ...)`, `teardown()`,
  `apply_external_impulse(slot, imp, torque)`, `set_host_input`, `input_queue`, `position_history`,
  signal `guest_input_applied(input, prev_input, sim_delta)` — the arena feeds it to
  `CombatRig.step_slot(1, ...)` so the Guest's fire / Special / weapon cycle run on the Host (T-013b).
- `GuestSession`: `setup(transport, host_car, guest_car, match_id, auth)`, `teardown()`,
  `set_local_input`, `prediction`, `interpolator`, `rtt_ms`, `synced_time_scale`.
- `GuestPrediction`: `record(seq, state)`, `reconcile(car, host_car, ack_seq, newest, ts, now_ms)`.
- `SnapshotInterpolator`: `push(snap, now_ms)`, `advance(now_ms)`, `sample()`, `playout_tick()`.
- `PositionHistory`: `record(slot, pos, now_ms)`, `sample(slot, ago_ms) -> Vector3`, `clear()`.
- `MatchSession`: `setup(...)`, `set_arena(id)` (Host), `set_car(id)`, `set_ready(on)`, `auto_start`,
  `optimizing`/`peer_optimizing`, `start_match()`, `vote_rematch()`, `teardown()`; signals `lobby_ready`,
  `lobby_changed`, `match_starting`, `rejected`, `peer_left`, `rematch_ready`. Handshake on `peer_connected`.
- `NetBattle`: `launch(parent, transport, is_host, match_start)`, `teardown()`, `battle`,
  `host_session`, `guest_session`; signal `match_finished(winner, host_wins, guest_wins)`.

## Tests
- `tests/unit/test_{loopback_transport,connection_fsm,host_input_queue,net_codec}.gd`.
- `tests/sim/test_loopback_driving.gd` (fixture `tests/support/loopback_harness.gd`).
- `tests/sim/test_loopback_combat_slice.gd` — T-013b scripted 2P duel (all weapons, Compactor both
  roles, KO slow-mo); owner checklist `docs/playbooks/2p-combat-slice.md`.
- `tests/sim/test_multiplayer_match.gd`, `tests/net_real/test_lan_match_session.gd` (T-022);
  `tests/unit/test_lobby_session.gd` + `tests/net_real/test_lan_discovery.gd` (T-023); protocol guards.
- `tests/net_real/test_host_leave.gd` — Host/scan → Leave/Back exit paths (crash 2026-12-05 regression).

## Gotchas
- Godot 4.6 leaks scripts at exit ("N resources still in use", fails `verify.sh`) when a subclass
  of a project class uses its **own** `class_name` at runtime (`X.new()`, `Array[X]`, `as X`, a
  typed `var v: X = <Variant>`) and the base script happens to load first. Inside such a class use
  `new()` and base-typed peers (see `loopback_match_transport.gd`); plain annotations are fine.
