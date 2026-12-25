# game/net

## Scope
`MatchTransport` (`Nearby`, `LAN`, `Loopback`), FSM, host/guest sessions, prediction, interpolation,
lobby (ADR 0004, 0012). Multiplayer talks only to `MatchTransport`; net nodes use `PROCESS_MODE_ALWAYS`.

## Files
- `match_transport.gd`, `loopback_match_transport.gd`, `lan_match_transport.gd` (+`connection_failed`),
  `nearby_match_transport.gd`, `lan_discovery.gd` (UDP 47777, broadcast + `/24` probe, ADR 0026), `host_finder.gd` (LAN-first, `skip_lan`).
- `connection_fsm.gd` (`ConnectionFsm`), `host_input_queue.gd` (`HostInputQueue`) — FSM + jitter queue.
- `host_cars.gd` (`HostCars`, per-car boost / flags / snapshot part), `host_session.gd` (`HostSession`), `guest_session.gd` (`GuestSession`) — Host (30 Hz snapshots,
  event forwarding, `apply_external_impulse`) & Guest sessions (T-008b, T-024 degradation).
- `guest_prediction.gd` (`GuestPrediction`), `snapshot_interpolator.gd` (`SnapshotInterpolator`),
  `position_history.gd` (`PositionHistory`) — prediction/authority-follow, 100 ms playout, rewind; `world_clock.gd` (`WorldClock`, slow-mo-scaled Host clock on the Guest).
- `face_cam_stream.gd` (`FaceCamStream`) — low-priority 2P Face-Cam stream + adaptive FPS (T-026b).
- `match_session.gd` (`MatchSession`, T-022/T-023) + `session_handshake.gd` (`SessionHandshake`) — handshake, Host arena, session tuning, rematch;
  T-023: `set_car`/`set_ready`, `auto_start` + `lobby_gate.gd` (`LobbyGate`) Nearby bandwidth gate;
  `lobby_pack_sync.gd` (`LobbyPackSync`, T-027c): `pack_spec`, peer stand-in, background download, `pack_hash`; `lobby_mode.gd` (`LobbyMode`, T-059: duel / co-op + bots, `MatchSession.mode`).
- `net_battle.gd` (`NetBattle`, T-022) — launches the networked Best-of-3 `BattleScene` on the Host
  arena from `match_start`, wires Host/Guest sessions + Guest input + Face-Cam; `match_finished`.
- `net_link.gd` (`NetLink`, `diagnostics()`) + `net_permission_gate.gd` (`NetPermissionGate`) — shared 2P transport/perm layer.
- `link_degradation.gd` (`LinkDegradation`, T-024) — adaptive 4-stage Nearby degradation ladder (rate/proj cap).

## Public API
- `MatchTransport`: signals `peer_connected`, `peer_disconnected`, `packet_received`;
  `send_reliable`, `send_fast`, `poll`, `close`, `is_connected_peer`, `transport_name`.
- `LoopbackMatchTransport`: `create_pair(seed)`, `configure(lat, jit, drop)`, `connect_pair()`, `disconnect_pair(reason)`, `pending_count()`.
- `ConnectionFsm`: `State`, `transition`, `mark_packet_received`, `on_transport_disconnected`, `tick`, `reset`,
  `state_name`, `on_log`. `HostInputQueue`: `push_batch(newest_seq, inputs)`, `pop_tick()`, `depth`, `reset`.
- `HostSession`: `setup(transport, host_car, guest_car, match_id, auth, ...)`, `teardown()`, `set_host_input`,
  `add_bot_car(car, meter)`, `guest_alive`, `apply_external_impulse(slot, imp, torque)`, `request_slow_mo()` (debug), `input_queue`, `position_history`,
  signal `guest_input_applied(input, prev_input, sim_delta)` — the arena feeds it to
  `CombatRig.step_slot(1, ...)` so the Guest's fire / Special / weapon cycle run on the Host (T-013b).
- `GuestSession`: `setup(transport, host_car, guest_car, match_id, auth)`, `teardown()`,
  `add_remote_car(slot, car)`, `set_local_input`, `prediction`, `interpolator`, `rtt_ms`, `synced_time_scale`.
- `GuestPrediction`: `record(seq, state)`, `reconcile(car, host_car, ack_seq, newest, ts, now_ms)`.
- `SnapshotInterpolator`: `push(snap, now_ms)`, `advance(now_ms)`, `sample()`, `playout_tick()`;
  `PositionHistory`: `record(slot, pos, now_ms)`, `sample(slot, ago_ms) -> Vector3`, `clear()`.
- `MatchSession`: `setup(...)`, `set_arena(id)` (Host), `set_car(id)`, `set_ready(on)`, `auto_start`,
  `optimizing`/`peer_optimizing`, `start_match()`, `vote_rematch()`, `teardown()`; signals `lobby_ready`,
  `lobby_changed`, `match_starting`, `rejected`, `peer_left`, `rematch_ready`. `packs.peer_vehicle(peer_car)` = car to show; `packs.resume()` after a match.
- `NetBattle`: `launch(parent, transport, is_host, match_start, bot_level)`, `push_local_input(input)`, `teardown()`, `battle`,
  `host_session`, `guest_session`; signal `match_finished(winner, host_wins, guest_wins)`.
- `NetLink` (child node, polls itself): `host(nick, port) -> {lan, nearby}`, `scan()`, `join_lan(ip,
  port, host_id)`, `join_nearby(ep, nick)`, `adopt(t, peer)`, `close()`, `is_advertising()`, `transport`,
  `lan`, `nearby`, `finder`; signals `connected`, `disconnected`, `join_failed`, `nearby_error`. Screens
  tear down battle + `MatchSession` first, then `close()`, then `SceneRouter.reset_runtime_state()`.
- `NetPermissionGate`: `request(action)`; signals `run(action)`, `status(text_key)`.

## Tests
- `tests/unit/test_{loopback_transport,connection_fsm,host_input_queue,net_codec}.gd`; `tests/sim/test_loopback_driving.gd`.
- `tests/sim/test_loopback_combat_slice.gd` — T-013b 2P duel; owner checklist `docs/playbooks/2p-combat-slice.md`.
- `tests/sim/{test_net_battle,test_loopback_coop,test_multiplayer_match,test_loopback_degradation_and_soak}.gd`, `tests/net_real/test_lan_match_session.gd`;
  `test_{lobby_session,link_degradation_and_oem}.gd`, `net_real/test_{lan_discovery,host_leave,host_double_press}.gd`.

## Gotchas
- Godot 4.6 leaks scripts at exit ("N resources still in use", fails `verify.sh`) when a subclass of a
  project class uses its **own** `class_name` at runtime (`X.new()`, `Array[X]`, `as X`, typed `var v: X =
  <Variant>`) and the base loads first: use `new()` + base-typed peers (`loopback_match_transport.gd`).
