# T-008 — 2P Driving Spike: `MatchTransport`, Codec & Guest Prediction (LAN)

- **Status:** queued (after T-007)
- **Read first (context budget):** [specs/networking.md](../../specs/networking.md) (§1, §3, §4.2), [ADR 0012](../decisions/0012-netcode-prediction-clocks-and-early-spike.md), `game/core/tuning_config.gd`, `game/sim/chassis_physics.gd`
- **Touch ONLY:** `game/net/` (`match_transport.gd`, `loopback_match_transport.gd`, `lan_match_transport.gd`, `host_sync.gd`, `guest_sync.gd`), `game/core/net_codec.gd`, `game/config/default_tuning.json` (`net.*`), `game/tests/test_net_codec.gd`, `game/tests/test_net_loopback.gd`, a debug-only `game/ui/net_spike.tscn`

## Goal
Answer early: *does Guest driving feel good with host-authoritative physics?* Build the lasting
transport foundation (not throwaway code) and get two cars driving in one arena across two
processes/devices.

## Requirements
1. `MatchTransport` interface + `LoopbackMatchTransport` (latency/jitter/drop knobs) + minimal
   `LanMatchTransport` (direct IP connect is enough; discovery comes in T-022).
2. `net_codec.gd`: `InputPacket` (12 B, counters for one-shots) and `StateSnapshotPacket` with
   cars only (projectile/props fields encoded as zero). Round-trip + size tests.
3. Host applies Guest input to the second car; Guest predicts its own car (history ring buffer +
   `last_input_seq` correction + hard-snap threshold) and interpolates the opponent (`100 ms` buffer).
4. Debug screen `net_spike.tscn`: Host / Join-by-IP buttons, live RTT, jitter, snapshot gaps,
   correction magnitude; all logged as `[NET]` to `FlightRecorder`.
5. Headless loopback test: 10 s of scripted inputs at `80 ms` RTT, `20 ms` jitter, `5%` drop →
   Guest's predicted car stays within `1.5 m` of Host state on average; one-shot boost counter
   never lost.

## Done when
- `./scripts/verify.sh --quick` green; two desktop instances (or phone + Mac on Wi-Fi) drive
  together over LAN. Owner playtest feedback recorded in STATUS (`waiting for owner` allowed).
