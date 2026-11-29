# T-023 — Nearby Connections Production Hardening

- **Status:** queued (after T-022)
- **Read first (context budget):** [specs/networking.md](../../specs/networking.md) (§1.1, §5, §6), `android-plugin/AGENTS.md`, `game/net/nearby_match_transport.gd`, T-009 go/no-go ADR
- **Touch ONLY:** `android-plugin/`, `game/net/nearby_match_transport.gd`, `game/ui/wireless_lobby.*` (permission/disconnect states only)

## Goal
Turn the T-009 minimal plugin into a robust production path on real phones.

## Requirements
1. Permissions UX: lazy request per API level (§6), denied → "Open Settings" / "Use Wi-Fi (LAN)
   instead"; Location-services check on API ≤ 32.
2. Lifecycle: clean teardown on leave/rematch/app background; no leaked advertising/discovery;
   reconnect attempt during the `3 s` stall window.
3. Disconnect rules (`3 s` freeze, `8 s` end) verified on device; `bandwidth_changed` + RTT samples
   logged as `[NET]`.
4. JUnit tests for permission selection per SDK level and endpoint state machine (`.kt` ≤ 300 lines).
5. Optional (only if decided by ADR after playtests): `TYPE_GAME_ROTATION_VECTOR` tilt source.

## Done when
- `./scripts/verify.sh` green. **Owner step:** 10 consecutive connect → match → rematch cycles on
  two phones without a stuck state (`waiting for owner` allowed).
