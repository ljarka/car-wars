# T-020 — `LanMatchTransport` (ENet/UDP) & 1-Tap Shared 2P Lobby UI

- **Status:** queued (after T-019)
- **Read first (context budget):** [specs/networking.md](../../specs/networking.md) (Sections 1 & 2), `game/net/match_transport.gd`, `game/net/net_match_driver.gd`
- **Touch ONLY:** `game/net/lan_match_transport.gd`, `game/ui/wireless_lobby.*`, `game/tests/test_lan_discovery.gd`

## Goal
Implement UDP broadcast discovery + `ENetMultiplayerPeer` (`LanMatchTransport`) and the 1-tap
Shared 2P Lobby UI (`ui:lobby.nearby`) so two instances on Mac, emulators, or Wi-Fi pair & battle.

## Requirements
1. `LanMatchTransport`: UDP broadcast beacon/scanner (`port 47777`) + `ENetMultiplayerPeer` (`port 47778`, reliable control channel + unreliable sequenced snapshot channel) + `3 s` stall banner / `8 s` disconnect timeout.
2. `wireless_lobby.tscn` + `.gd`: **Host** / **Join** 1-tap list (no PIN) → Shared Lobby where both players independently pick any car (P1/P2 paint preview), Host picks Arena, both tap **READY** → `3-2-1` Battle (Sandbox cheats locked off) → Rematch.
3. Headless `test_lan_discovery.gd` verifying localhost Host/Guest handshake & lobby state sync.

## Done when
- `./scripts/verify.sh --quick` green; two local Godot instances pair in 1 tap and complete a 2P match.
