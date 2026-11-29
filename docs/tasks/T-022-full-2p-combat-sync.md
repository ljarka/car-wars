# T-022 — Full 2P Combat Integration (Guest Presentation, Session Tuning & Full Match)

- **Status:** queued (after T-021)
- **Read first (context budget):** [specs/networking.md](../../specs/networking.md) (§3, §4), [docs/tuning-panel.md](../tuning-panel.md) §5, [ADR 0015](../decisions/0015-authority-and-sim-events-from-day-one.md), `game/net/AGENTS.md`, `game/sim/AGENTS.md`, `game/core/AGENTS.md`
- **Touch ONLY:** `game/core/net_codec.gd`, `game/net/`, `game/sim/match_controller.gd` (session hooks only), `game/tests/sim/test_multiplayer_match.gd`, `game/tests/sim/test_net_loopback.gd`, shared files

## Goal
Every feature since T-010 already emits its events and snapshot state (ADR 0015). This task makes the
Guest *present* all of it correctly and runs a complete Best-of-3 over lossy loopback and LAN.

## Requirements
1. Codec complete and size-asserted: full `StateSnapshotPacket` (`u64` props, `u16` pickups,
   `round_index`, all status flags, ≤ 16 projectiles with the §3.5 priority), all `combat_event`
   kinds, `hello` with `protocol_version` + `sim_schema_hash` + `sim_defaults_hash`,
   `match_start` with `match_id` + `seed` + `tuning_diff`, and stale-packet guards
   (`match_id_hash`, monotonic `event_seq`).
2. Session tuning (§4.3): Host sends only `sim` overrides; Guest session config = defaults + diff
   (in memory), its `local` overrides kept, nothing written to disk, and Guest's own `sim` overrides
   are restored in memory on session end/disconnect; `sim` tabs read-only in `TUNE` on both phones;
   sandbox bar hidden; protocol/schema/default hash mismatch → `reject`.
3. Guest presentation: `time_scale` from snapshots only; Compactor victim freeze/unfreeze from
   snapshot bit 5 and Guest-Crusher smooth `eject` blend; `prop_destroyed` filtered by `round_index`
   with single-play explosion VFX; projectile `pitch` + extrapolate-then-hide; `boost_denied` /
   `special_denied` feedback; VFX/HUD/haptics from received events through the same `sim_event` path.
4. Test (`--fixed-fps 60`, `80 ms` RTT, `20 ms` jitter, `5%` drop): a scripted full match where both
   sides end with identical round results, HP within tolerance, barrels identical, a Compactor grab
   on the Guest car, slow-mo mirrored, `tuning_diff` applied and Guest's overrides file untouched;
   hash mismatch rejected, stale `event_seq` ignored, and wrong-`match_id` snapshots dropped.

## Done when
- `./scripts/verify.sh` green; two desktop instances play a full match over LAN (join by IP).
