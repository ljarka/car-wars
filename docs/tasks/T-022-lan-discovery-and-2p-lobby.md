# T-022 — LAN Discovery & 1-Tap Shared 2P Lobby UI

- **Status:** queued (after T-021)
- **Read first (context budget):** [specs/networking.md](../../specs/networking.md) (§1, §2, §6), `game/net/match_transport.gd`, `game/net/lan_match_transport.gd`, `game/net/nearby_match_transport.gd`
- **Touch ONLY:** `game/net/lan_match_transport.gd`, `game/net/lobby_session.gd`, `game/ui/wireless_lobby.*`, `game/tests/test_lan_discovery.gd`

## Goal
UDP broadcast discovery for LAN, one combined Join list (Nearby + Wi-Fi badges), version handshake,
and the Shared Lobby (`ui:lobby.nearby`), replacing the T-008/T-009 debug spike screen for players.

## Requirements
1. LAN beacon/scanner (`port 47777`), host list with live add/remove.
2. `hello` version check (`proto` mismatch → `reject` + localized "update the app" message).
3. `wireless_lobby.tscn` + `.gd`: Host / Join 1-tap list (no PIN) → both pick any car (P1/P2 paint
   preview), Host picks arena, both READY → `3-2-1` → Rematch / Leave.
4. Headless `test_lan_discovery.gd`: localhost discovery, handshake (incl. version reject), lobby sync.

## Done when
- `./scripts/verify.sh --quick` green; two local instances pair in 1 tap and complete a match.
