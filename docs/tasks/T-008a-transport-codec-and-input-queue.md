# T-008a — `MatchTransport`, Loopback, Connection FSM, Codec & Host Input Queue (Pure Layer)

- **Status:** queued (after T-007c hand-over; the look approval may still be pending)
- **Read first (context budget):** [specs/networking.md](../../specs/networking.md) (§1 table, §1.2, §3.3, §4), [ADR 0012](../decisions/0012-netcode-prediction-clocks-and-early-spike.md) (items 2, 3, 9), `game/core/AGENTS.md`, `game/net/AGENTS.md`
- **Touch ONLY:** `game/net/match_transport.gd`, `game/net/loopback_match_transport.gd`, `game/net/connection_fsm.gd`, `game/net/host_input_queue.gd`, `game/core/net_codec.gd`, `game/core/net_codec_input.gd`, `game/core/net_codec_snapshot.gd`, `game/core/net_codec_reliable.gd`, `game/tests/unit/test_net_codec.gd`, `game/tests/unit/test_host_input_queue.gd`, `game/tests/unit/test_connection_fsm.gd`, `game/tests/unit/test_loopback_transport.gd`, shared files (`net.*` tuning keys)
- **Subsystems:** `net/`, `core/` — no scenes, no physics; everything here is unit-testable

## Goal
The lasting, pure foundation of 2P: transport interface, deterministic loopback, wire codecs with
exact sizes, the Host input queue and the connection FSM.

## Requirements
1. `MatchTransport` interface (`send_reliable`, `send_fast`, `poll`, signals) +
   `LoopbackMatchTransport` (latency / jitter / drop knobs on the virtual `RealClock`,
   deterministic seed; passes **bytes**, never object references).
2. Codec (pre-split files, each ≤ 300 lines): `InputPacket` (`12 + 4·n` B, `n = 1..12`,
   `n = clamp(2·ceil(60/send_hz), 4, 12)`), `StateSnapshotPacket` ↔ `SnapshotState`
   (`115 + 19·N` B, max `419 B`; `u16 status_flags`, angular velocity), reliable JSON framing
   (`0x10`, `≤ 30 000 B` assert, `full_precision`) with `ping`/`pong` and the `combat_event`
   envelope (`match_id`, `event_seq`, `sim_tick`, `kind`, `data`). Round-trip + exact size tests.
3. `host_input_queue.gd` (pure): one input per tick, target depth, starvation repeat → neutral
   after `net.input_starved_neutral_ticks`, overflow drop at depth `> 4`, duplicate seqs ignored,
   counters applied exactly once.
4. `connection_fsm.gd` (pure, networking §1.2): states, `STALLED` at `3.0 s`, `ENDED` at `8.0 s`
   or on transport disconnect, invalid transitions reported; driven by `RealClock`.
5. `game/net/AGENTS.md` Public API for T-008b/c and T-009.

## Done when
- `./scripts/verify.sh --quick` green; codec sizes match networking §4.2 exactly.
