# T-024 — Nearby Connections Production Hardening

- **Status:** queued (after T-023)
- **Read first (context budget):** [specs/networking.md](../../specs/networking.md) (§1.1, §5, §6), `android-plugin/AGENTS.md`, `game/net/AGENTS.md`, the T-009 go/no-go ADR
- **Touch ONLY:** `android-plugin/`, `game/platform/android_bridge.gd`, `game/net/nearby_match_transport.gd`, `game/ui/wireless_lobby.*` (permission/location/disconnect states only)

## Goal
Turn the T-009 minimal Nearby path into a robust production path on real phones.

## Requirements
1. Permissions UX: lazy request per API level (§6 table), denied → "Open Settings" / "Use Wi-Fi (LAN)
   instead"; Location-services check + "Turn on Location" on API ≤ 32; permanently-denied detection.
2. Lifecycle: clean teardown on leave/rematch/app background (stop advertising/discovery, release
   multicast lock); no leaked endpoints; reconnect attempt during the `3 s` stall window.
3. Disconnect rules (`3 s` pause via `get_tree().paused` + time-scale reset, `8 s` end) verified on
   device; `bandwidth_changed`, RTT samples, in-flight max and backpressure drops logged as `[NET]`.
4. JUnit tests for permission selection per SDK level, endpoint state machine, and in-flight
   accounting (`.kt` ≤ 300 lines each).
5. Optional (only if decided by ADR after playtests): `TYPE_GAME_ROTATION_VECTOR` tilt source.

## Done when
- `./scripts/verify.sh` green. **Owner step:** 10 consecutive connect → match → rematch cycles on
  two phones without a stuck state, incl. one deny-then-grant permission run (`waiting for owner`
  allowed).
