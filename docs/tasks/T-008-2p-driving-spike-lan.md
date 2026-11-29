# T-008 — 2P Driving Spike: `MatchTransport`, Codec, Host Input Queue & Guest Prediction (LAN)

- **Status:** queued (after T-007)
- **Read first (context budget):** [specs/networking.md](../../specs/networking.md) (§1, §3, §4.2), [ADR 0012](../decisions/0012-netcode-prediction-clocks-and-early-spike.md), `game/core/AGENTS.md`, `game/sim/AGENTS.md`, `game/arenas/AGENTS.md`
- **Touch ONLY:** `game/net/` (`match_transport.gd`, `loopback_match_transport.gd`, `lan_match_transport.gd`, `host_session.gd`, `guest_session.gd`, `guest_prediction.gd`, `snapshot_interpolator.gd`, `host_input_queue.gd`), `game/core/net_codec.gd`, `game/ui/net_spike.tscn` (+ `.gd`, debug only), `game/tests/unit/test_net_codec.gd`, `game/tests/sim/test_net_loopback.gd`, shared files (`net.*` tuning keys)
- **Subsystems:** `net/`, `core/` (+ debug screen)

## Goal
Answer early: *does Guest driving feel good with host-authoritative physics?* Build the lasting
transport foundation (not throwaway code) and get two cars driving in the sandbox across two
processes/devices.

## Requirements
1. `MatchTransport` interface + `LoopbackMatchTransport` (latency/jitter/drop knobs, deterministic
   seed) + minimal `LanMatchTransport` (join by IP; discovery comes in T-023).
2. `net_codec.gd`: batched `InputPacket` (`12 + 4·n` B with `match_id_hash`) and
   `StateSnapshotPacket` (`101 + 19·N` B, max `405 B`: `match_id_hash`, monotonic `snapshot_seq`,
   `sim_tick`, `last_input_seq`, header + cars; props/pickups/projectiles encoded empty); round-trip
   + exact size tests; reliable JSON framing (`0x10`, `≤ 30 000 B` assert) with `ping`/`pong` and
   generic `combat_event` envelope (`match_id`, `event_seq`, `kind`, `data`).
3. `host_session.gd`: sets `Authority.is_authority = true`, uses a default spike `match_id` (`1`)
   until T-022/T-023 `match_start`, forwards every `Authority.sim_event` as a reliable `combat_event`
   (so T-010..T-017 can extend `test_net_loopback.gd` without modifying `game/net/`), runs the second
   car from `host_input_queue.gd` (one input per tick, starvation/overflow rules §3.3 incl. widened
   cap across `time_scale` transitions), sends snapshots at `30 Hz` real time. `guest_session.gd`:
   `is_authority = false`, re-emits received `combat_event`s on `Authority` (dropping stale
   `event_seq`), own car predicted (`guest_prediction.gd`: history ring, `last_input_seq` blend,
   snap rules + interpolation reset), opponent via `snapshot_interpolator.gd` (`100 ms`, keyed by
   `sim_tick` + `snapshot_seq` deduplication for slow-mo, extrapolate ≤ `150 ms`).
4. `net_spike.tscn`: Host / Join-by-IP, live RTT, jitter, snapshot gaps, input starvation,
   correction magnitude; all logged as `[NET]`.
5. Loopback sim test (`--fixed-fps 60`): 10 s scripted inputs at `80 ms` RTT, `20 ms` jitter,
   `5%` drop, at send rates `60` and `30 Hz` → ADR 0012 assertions (avg error `< 1.5 m`, no input
   gaps after warm-up, every boost counter increment applied exactly once).

## Done when
- `./scripts/verify.sh` green; two desktop instances (or phone + Mac on Wi-Fi) drive together over
  LAN. Owner playtest feedback recorded in STATUS (`waiting for owner` allowed).
