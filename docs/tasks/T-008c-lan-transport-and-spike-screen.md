# T-008c — `LanMatchTransport` (ENet, Join by IP) & 2P Spike Screen

- **Status:** done (Antigravity, 2026-12-01); waiting for owner: 2-phone LAN driving checklist
- **Read first (context budget):** [specs/networking.md](../../specs/networking.md) (§1, §1.2), [ADR 0006](../decisions/0006-headless-verify-and-subsystem-boundaries.md) (real-socket tier), `game/net/AGENTS.md`, `game/ui/AGENTS.md`, `game/arenas/AGENTS.md` (sandbox API)
- **Touch ONLY:** `game/net/lan_match_transport.gd`, `game/ui/net_spike.tscn` (+ `.gd`, debug only), `game/tests/net_real/test_lan_enet.gd`, `docs/playbooks/2p-driving-spike.md`, shared files

## Goal
Two cars driving in the sandbox across two processes/devices over LAN, with live link telemetry.

## Requirements
1. Minimal `LanMatchTransport` (`ENetMultiplayerPeer`, port `47778`, channel 0 reliable, channel 1
   unreliable ordered, join by IP; discovery comes in T-023) driving `connection_fsm`
   (`PERMISSION_GATE` passes through). Poll node is `PROCESS_MODE_ALWAYS`.
2. `net_spike.tscn`: Host / Join-by-IP, live RTT (input echo), jitter, snapshot gaps, input
   starvation, correction magnitude, authority-follow count; all logged as `[NET]`. Debug buttons:
   **`IMPULSE`** (Host knocks the Guest car back + up) and **`SLOW-MO`** (Host runs `0.35x` for
   `0.6 s`) so prediction under combat-like forces can be felt before weapons exist.
3. `tests/net_real/test_lan_enet.gd` (no `--fixed-fps`, wall clock, ephemeral ports on
   `127.0.0.1`, ≤ 10 s): connect, exchange fast + reliable packets, stall → `STALLED`, close →
   `ENDED`.
4. `docs/playbooks/2p-driving-spike.md`: owner checklist — drive, ram head-on and from the side,
   press `IMPULSE` and `SLOW-MO`, background the Guest app for 5 s, then `COPY FOR AI` on both.

## Done when
- `./scripts/verify.sh` green; two desktop instances drive together over LAN. **Owner step:**
  phone + Mac (or two phones) on Wi-Fi, checklist feedback recorded in STATUS
  (`waiting for owner` allowed).
