# T-019 — Binary Packet Codec, `LoopbackMatchTransport` & Host-Auth Sync

- **Status:** queued (after T-018)
- **Read first (context budget):** [specs/networking.md](../../specs/networking.md), [docs/tuning-panel.md](../tuning-panel.md) (Section 5), `game/sim/match_controller.gd`, `game/core/tuning_config.gd`
- **Touch ONLY:** `game/core/packet_codec.gd`, `game/net/match_transport.gd`, `game/net/loopback_match_transport.gd`, `game/net/net_match_driver.gd`, `game/tests/test_multiplayer_sync.gd`

## Goal
Implement compact binary/JSON codecs, `LoopbackMatchTransport`, and Host-Authoritative 60 Hz sync
(including synchronized *Burnout* Slow-Mo, Garbage Truck Compactor grab, `u32` prop/crate bitmasks,
and transient **Host `tuning_diff` sync** in `match_start`).

## Requirements
1. `packet_codec.gd`: `12 B` `InputPacket` + `~98–164 B` `StateSnapshotPacket` + reliable JSON `match_start` (carrying Host's `tuning_diff`) & `combat_event` codec.
2. `MatchTransport` base class + `LoopbackMatchTransport` (configurable jitter & packet drop).
3. `NetMatchDriver`: Host runs 60 Hz authoritative sim; Guest applies Host's transient `tuning_diff` for the session (without overwriting Guest's saved `user://tuning_overrides.json`), sends `30 Hz` inputs, interpolates `30 Hz` snapshots (`40 ms` buffer), and mirrors `time_scale_percent`.
4. Headless `test_multiplayer_sync.gd` verifying codec round-trips, Host `tuning_diff` sync, barrel bitmask, Compactor grab, Slow-Mo sync, and KO victory over lossy loopback.

## Done when
- `./scripts/verify.sh --quick` passes all codec and loopback 2P match tests (`≤ 300` lines per file).
