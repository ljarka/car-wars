# T-022 — Full 2P Match Integration (Session Tuning, Handshake Codec & Full Match)

- **Status:** in progress (opencode, 2026-12-05)
- **Read first (context budget):** [specs/networking.md](../../specs/networking.md) (§3.5, §4.1, §4.3), [docs/tuning-panel.md](../tuning-panel.md) §5, `game/net/AGENTS.md`, `game/sim/match/AGENTS.md`, `game/config/AGENTS.md`, the T-013b ADR/playbook notes
- **Touch ONLY:** `game/core/net_codec_reliable.gd`, `game/net/` (`match_session.gd` + session hooks), `game/sim/match/match_controller.gd` (session hooks only), `game/tests/sim/test_multiplayer_match.gd`, `game/tests/unit/test_net_protocol_guards.gd`, shared files

## Goal
Combat sync was proven in T-013b and every later feature (T-014 → T-018) shipped its own Guest
view. This task adds what a *match* needs — handshake messages, session tuning, `match_start` —
and runs a complete Best-of-3 on a real arena over lossy loopback and LAN.

## Requirements
1. Reliable codec complete: `hello` (`protocol_version`, `sim_schema_hash`,
   `sim_defaults_hash`), `match_start` (`match_id`, `seed`, `tuning_diff`, `sim_config_hash`),
   `reject` reasons, `rematch_vote`, `leave_lobby`; stale-packet guards (`match_id_hash`,
   monotonic `event_seq`).
2. Session tuning (§4.3): Host sends only `sim` overrides; Guest session config = defaults + diff
   (in memory), verifies `sim_config_hash`, keeps its `local` overrides, writes nothing to disk and
   restores its own `sim` overrides on session end/disconnect; `sim` tabs read-only in `TUNE` on
   both phones; sandbox bar hidden.
3. `match_session.gd`: `match_start` → `MatchController` on both sides (arena, cars, seed), round
   flow from Host events, rematch with a new `match_id`.
4. `test_multiplayer_match.gd` (`--fixed-fps 60`, `80 ms` RTT, `20 ms` jitter, `5%` drop): a
   scripted full match on Desert Canyon where both sides end with identical round results, HP
   within tolerance, identical barrels, a Compactor grab on the Guest car, slow-mo mirrored,
   `tuning_diff` applied and Guest's overrides file untouched. Guards test: hash mismatches and a
   wrong `sim_config_hash` rejected, stale `event_seq` ignored, wrong-`match_id` snapshots dropped.
5. All four Specials and both prop kinds are exercised once over loopback (reuse the per-feature
   loopback tests; add only missing cross-feature cases).

## Done when
- `./scripts/verify.sh` green; two desktop instances play a full match over LAN (join by IP).
