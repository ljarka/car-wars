# T-023 — LAN Discovery & 1-Tap Shared 2P Lobby UI

- **Status:** done (opencode, 2026-12-05)
- **Read first (context budget):** [specs/networking.md](../../specs/networking.md) (§1, §2, §4.1, §6), `game/net/AGENTS.md`, `game/platform/AGENTS.md`, `game/ui/AGENTS.md`
- **Touch ONLY (revised 2026-12-05 against what T-008a/T-009/T-022 actually built):**
  `game/net/lan_discovery.gd` (unicast test mode), `game/net/host_finder.gd` (LAN-preferred join),
  `game/net/match_session.gd` (ready toggles, car pick, bandwidth gate, auto-start — replaces the
  planned `lobby_session.gd`: T-022 already built the handshake/session-tuning/rematch here),
  `game/net/lobby_gate.gd` (pure gate helper), `game/ui/wireless_lobby.*` + `lobby_car_picker.gd` +
  `lobby_join_panel.gd`, `game/ui/scene_router.gd` (route players to the lobby), `game/ui/battle_scene.gd`
  (audio-follow seam), `game/ui/net_spike.gd` (stays the debug screen; LAN-preferred join fix),
  `game/tests/unit/test_lobby_session.gd`, `game/tests/net_real/test_lan_discovery.gd`,
  `game/tests/capture/lobby_capture.*`, shared files (tuning JSONs, `strings.csv`, `AGENTS.md`)

## Goal
UDP broadcast discovery for LAN, one combined Join list (Nearby + Wi-Fi badges + join by IP), the
version/defaults handshake, and the Shared Lobby (`ui:lobby.nearby`), replacing the T-008c/T-009
debug spike screen for players.

## Requirements
1. `lan_discovery.gd` + `host_finder.gd` **already exist** (T-009): beacon/scanner on `47777`
   (`set_broadcast_enabled(true)`), live add/remove with timeout, Android multicast lock via
   `AndroidBridge`. Add: unicast `127.0.0.1` + ephemeral-port mode for tests (real-socket tier,
   wall clock, ADR 0006); `HostFinder.join_target(entry)` prefers **LAN** when both badges exist.
   "Join by IP" field (hint `10.0.2.2` on the emulator). The Host already stops advertising on
   both transports at the first `peer_connected` (Kotlin `onConnectionResult` stops
   advertising/discovery + rejects late peers; ENet rejects late peers; the UI stops the LAN
   beacon) — keep that guarantee in the new lobby.
2. Lobby state machine = **extend T-022 `MatchSession`** (no separate `lobby_session.gd`):
   `hello` → protocol/schema/defaults checks → `lobby_state` (already there) + `set_car(id)` /
   `set_ready(on)` for both peers, Host arena pick, both READY → **Nearby bandwidth gate** (§2:
   `HIGH`, or `net.nearby_upgrade_wait_s` counted from `peer_connected`, real time) → auto
   `match_start`. Transport-level `ConnectionFsm` (T-008a) already covers stall/disconnect;
   `rematch_vote`, `leave_lobby`, localized `reject` stay. New tuning keys (scope `local`):
   `net.nearby_upgrade_wait_s` (10 s), `net.host_list_empty_after_s` (6 s).
3. `wireless_lobby.tscn` + `.gd` (`ui:lobby.nearby`): Host / Join 1-tap list (no PIN) → both pick
   any car (P1/P2 paint preview, mirror matches allowed), Host picks arena, both READY →
   "Optimizing connection…" (Nearby) → `match_start` → `NetBattle` Best-of-3 (3-2-1 countdown is
   the Battle HUD's) → Rematch / Leave. Empty-list fallback after `net.host_list_empty_after_s`
   (Retry / Join by IP / Help). Permission/location states delegated to T-024 hooks (placeholders
   here). `SceneRouter.goto_multiplayer` routes here; `net_spike` stays the debug entry (Sandbox).
   T-022 follow-up: Guest audio re-follows slot 1 (`BattleScene.follow_audio`).
4. Tests: localhost unicast discovery + expiry, LAN-preferred join target, lobby car/ready sync,
   auto-start, bandwidth gate (already-`HIGH`, upgrade-in-time and timeout paths, fake Nearby
   transport), real-LAN lobby auto-start.
5. Capture every lobby state with `capture-scene.sh` (host waiting, join list, picking cars,
   optimizing, error states); inspect.

## Done when
- `./scripts/verify.sh` green; two local instances pair in 1 tap and complete a match; phone ↔ Mac
  on the same Wi-Fi discover each other (owner step allowed).

## Done note (2026-12-05)
- **Brief revised first** (living doc): `lan_discovery.gd` / `host_finder.gd` already existed
  (T-009) and T-022's `match_session.gd` already owned the handshake — so no separate
  `lobby_session.gd` / `host_list.gd`; the lobby extends `MatchSession` instead.
- **Discovery:** `LanDiscovery.start_advertising(..., dest_ip, dest_port)` unicast `127.0.0.1` +
  ephemeral ports for tests, `bound_port` exposed; `HostFinder.join_target(entry)` prefers LAN
  (also fixed in `NetSpike`). Host stops advertising on both transports at first `peer_connected`
  (Kotlin already did; lobby stops the LAN beacon).
- **Lobby session:** `MatchSession.set_car/set_ready`, `auto_start`, `lobby_changed`,
  `optimizing`/`peer_optimizing` replicated in `lobby_state`; `lobby_gate.gd` (`LobbyGate`, pure)
  implements the §2 Nearby bandwidth gate (HIGH or `net.nearby_upgrade_wait_s` from
  `peer_connected`, timeout logged `started_without_wifi_upgrade`); auto-rematch on both votes.
  New `local` tuning keys: `net.nearby_upgrade_wait_s` 10 s, `net.host_list_empty_after_s` 6 s.
- **UI:** `wireless_lobby.tscn/.gd` (`ui:lobby.nearby`) replaces the spike for players
  (`SceneRouter.goto_multiplayer`); `lobby_join_panel.gd` (perm gate, deduped 1-tap list, IP join
  with `10.0.2.2` hint, empty-list Retry/Help fallback). **Owner correction:** car & arena are
  picked on the SAME screens as solo — Title → Garage → Arena Select (`for_2p`: no bot difficulty,
  "In 2P the Host's arena applies", "TO LOBBY ▸") → lobby; the lobby shows both cars (P1/P2 paint
  swatches, mirror matches allowed) and the Host arena **read-only** (`lobby_car_picker.gd`),
  READY → gate → match. `net_spike` stays the Sandbox debug entry. Guest engine audio now
  follows slot 1 (`BattleScene.follow_audio`, T-022 follow-up). 22 new EN+PL `LOBBY_*`/`ARENA_*2P` strings.
- **Tests:** `unit/test_lobby_session.gd` (8: car/ready sync, auto-start, auto-rematch, gate
  already-HIGH / upgrade-in-time / timeout on `tests/support/fake_nearby_transport.gd`, LAN-first
  join, 2P flow Garage → Arena Select → Lobby, localized reject); `net_real/test_lan_discovery.gd`
  (3: unicast discovery + expiry, discovery → 1-tap ENet join → auto-start, lobby double-Host
  guard). Full `verify.sh` green (144 unit + 127 sim + 7 net_real).
- **Captures:** `.captures/lobby-{setup,host_waiting,join_list,picking,optimizing,error}.png`
  + `arena-2p.png` inspected; dark lobby background kept for the one-look (ADR 0016).
- **Waiting for owner:** phone ↔ Mac / two-phone Wi-Fi discovery + 1-tap match playthrough.