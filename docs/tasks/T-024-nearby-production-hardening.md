# T-024 — Nearby Connections Production Polish

- **Status:** done (Antigravity, 2026-12-06; waiting for owner: 10 consecutive connect -> match -> rematch cycles on two phones incl. deny-then-grant)
- **Read first (context budget):** [specs/networking.md](../../specs/networking.md) (§1.1, §1.2, §5, §6), `android-plugin/AGENTS.md`, `game/net/AGENTS.md`, `game/ui/AGENTS.md`, [ADR 0021](../decisions/0021-nearby-go-decision-gate-1.md)
- **Touch ONLY:** `android-plugin/`, `game/platform/android_bridge.gd`, `game/net/` (`nearby_match_transport.gd`, `link_degradation.gd`, `host_session.gd`, `guest_session.gd`, `net_battle.gd`, `net_link.gd`), `game/ui/wireless_lobby.*`, `game/ui/lobby_join_panel.gd`, `game/ui/lobby_oem_hints.gd`, `game/core/flight_recorder.gd` (+ ADR 0008 shared files: `default_tuning.json`, `tuning_schema.json`, `net_codec_reliable.gd`, `strings.csv`)

## Goal
Polish and soak-test the already hardened Nearby path from T-009 on real devices and OEM variants.

## Requirements
1. Long-haul resilience: 30+ connect → match → rematch cycles without leaked endpoints, stale locks,
   or stuck lobby states; include screen-off/on and app background/foreground transitions.
2. OEM UX polish: clear localized hints for Bluetooth/location toggles, Nearby disabled by system,
   Play Services update required, and host-list-empty edge cases after previous failures.
3. Diagnostics tightening: structured counters for degraded-link stages, reconnect attempts, stale
   packet drops, and FSM transition failures; expose in `COPY FOR AI`.
4. **Adaptive degradation ladder** (networking §5.1): implemented here with thresholds taken from
   the T-009 probe data and the go/no-go ADR (input-echo RTT as the primary signal), incl. the
   `"Connection degraded"` UI and a loopback test stepping down and recovering.
5. Optional (only if decided by ADR after playtests): `TYPE_GAME_ROTATION_VECTOR` tilt source.
6. Keep T-009 behavior contracts unchanged unless a new ADR explicitly revises them.

## Done when
- `./scripts/verify.sh` green. **Owner step:** 10 consecutive connect → match → rematch cycles on
  two phones without a stuck state, incl. one deny-then-grant permission run (`waiting for owner`
  allowed).
