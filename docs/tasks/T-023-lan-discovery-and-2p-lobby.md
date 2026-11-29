# T-023 — LAN Discovery & 1-Tap Shared 2P Lobby UI

- **Status:** queued (after T-022)
- **Read first (context budget):** [specs/networking.md](../../specs/networking.md) (§1, §2, §4.1, §6), `game/net/AGENTS.md`, `game/platform/AGENTS.md`, `game/ui/AGENTS.md`
- **Touch ONLY:** `game/net/lan_match_transport.gd`, `game/net/lan_discovery.gd`, `game/net/lobby_session.gd`, `game/net/host_list.gd`, `game/ui/wireless_lobby.*`, `game/tests/net_real/test_lan_discovery.gd`, `game/tests/unit/test_lobby_session.gd`, shared files

## Goal
UDP broadcast discovery for LAN, one combined Join list (Nearby + Wi-Fi badges + join by IP), the
version/defaults handshake, and the Shared Lobby (`ui:lobby.nearby`), replacing the T-008c/T-009
debug spike screen for players.

## Requirements
1. `lan_discovery.gd`: beacon/scanner on `47777` (`set_broadcast_enabled(true)`), live add/remove
   with timeout; on Android holds the multicast lock via `AndroidBridge` while scanning; unicast
   `127.0.0.1` mode + ephemeral ports for tests (real-socket tier, wall clock, ADR 0006). "Join by
   IP" field (hint `10.0.2.2` on the emulator). `host_list.gd` (pure): merges Nearby + LAN entries
   by `host_instance_id` into one row with both badges, prefers LAN; the Host stops advertising on
   both transports at the first `peer_connected`.
2. `lobby_session.gd` (pure-ish state machine): `hello` → `protocol_version` +
   `sim_schema_hash` + `sim_defaults_hash` checks →
   `lobby_state` → READY → **Nearby bandwidth gate** (§2: `HIGH`, or `net.nearby_upgrade_wait_s`
   counted from `peer_connected`) → `match_start` (T-022 `match_session`); built on
   `connection_fsm` (T-008a); `rematch_vote`, `leave_lobby`, localized `reject`.
3. `wireless_lobby.tscn` + `.gd`: Host / Join 1-tap list (no PIN) → both pick any car (P1/P2 paint
   preview), Host picks arena, both READY → "Optimizing connection…" (Nearby) → `3-2-1` → Rematch /
   Leave. Permission/location states delegated to T-024 hooks (placeholders here).
4. Tests: localhost discovery, host-list dedupe, handshake incl. version and hash rejects, lobby
   sync, bandwidth gate (already-`HIGH`, upgrade-in-time and timeout paths, fake transport).
5. Capture every lobby state with `capture-scene.sh` (host waiting, join list, picking cars,
   optimizing, error states); inspect.

## Done when
- `./scripts/verify.sh` green; two local instances pair in 1 tap and complete a match; phone ↔ Mac
  on the same Wi-Fi discover each other (owner step allowed).
