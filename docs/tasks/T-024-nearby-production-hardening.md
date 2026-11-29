# T-024 — Nearby Connections Production Polish

- **Status:** queued (after T-023)
- **Read first (context budget):** [specs/networking.md](../../specs/networking.md) (§1.1, §1.2, §5, §6), `android-plugin/AGENTS.md`, `game/net/AGENTS.md`, the T-009 go/no-go ADR
- **Touch ONLY:** `android-plugin/`, `game/platform/android_bridge.gd`, `game/net/nearby_match_transport.gd`, `game/ui/wireless_lobby.*` (permission/location/disconnect states only)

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
