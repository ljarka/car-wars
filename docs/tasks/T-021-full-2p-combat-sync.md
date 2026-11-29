# T-021 — Full 2P Combat Sync (Snapshots, Combat Events, Slow-Mo & `tuning_diff`)

- **Status:** queued (after T-020)
- **Read first (context budget):** [specs/networking.md](../../specs/networking.md) (§3, §4), [docs/tuning-panel.md](../tuning-panel.md) (§5), `game/net/host_sync.gd`, `game/net/guest_sync.gd`, `game/core/net_codec.gd`
- **Touch ONLY:** `game/core/net_codec.gd`, `game/net/`, `game/sim/match_controller.gd` (hooks only), `game/tests/test_multiplayer_sync.gd`

## Goal
Extend the T-008 driving sync to full combat: everything in the snapshot and all reliable
`combat_event`s, so a complete Best-of-3 works over `LoopbackMatchTransport`.

## Requirements
1. Codec: full `StateSnapshotPacket` (`u64` props, `u16` pickups, projectiles ≤ 16) + JSON
   `match_start` (seed + Host `tuning_diff`) and all `combat_event` types; round-trip + size tests.
2. Host: combat authority, sends events; Guest: applies `tuning_diff` transiently (never writes
   `user://tuning_overrides.json`), mirrors `time_scale_percent` and `slow_mo_trigger`, plays
   VFX/SFX/haptics from events, hard-snaps own car on compactor grab/eject/respawn.
3. Sandbox cheats disabled in 2P.
4. Headless `test_multiplayer_sync.gd` over lossy loopback (`80 ms` RTT, `20 ms` jitter, `5%` drop):
   codec round-trips, `tuning_diff`, barrel bitmask, compactor grab on the Guest car, slow-mo sync,
   and a full match ending with the same result on both sides.

## Done when
- `./scripts/verify.sh --quick` green; two desktop instances play a full match over LAN.
