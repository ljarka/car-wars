# T-021 — Kotlin Google Nearby Connections (`P2P_POINT_TO_POINT`) Android Plugin

- **Status:** queued (after T-020)
- **Read first (context budget):** [specs/networking.md](../../specs/networking.md) (Sections 5 & 6), `android-plugin/AGENTS.md`, `game/net/match_transport.gd`
- **Touch ONLY:** `android-plugin/`, `game/net/nearby_match_transport.gd`

## Goal
Implement the full Kotlin `CarWarsNearby` Godot v2 Android plugin wrapping Google Play Services
Nearby Connections (`Strategy.P2P_POINT_TO_POINT`), Android 8–16 wireless permissions, and
`TYPE_GAME_ROTATION_VECTOR` landscape tilt, wired to `NearbyMatchTransport`.

## Requirements
1. `android-plugin/`:
   - Lazy wireless runtime permission check/request (`BLUETOOTH_ADVERTISE/CONNECT/SCAN`, `NEARBY_WIFI_DEVICES`, legacy location on API 26–30).
   - `Strategy.P2P_POINT_TO_POINT` (`io.carwars.p2p.v1`) advertising, discovery, 1-tap auto-accept connection, `Payload.fromBytes` fast packet transfer, and clean lifecycle teardown.
   - `getLandscapeTiltRad()` using `Sensor.TYPE_GAME_ROTATION_VECTOR` with `ROTATION_90`/`270` remapping.
   - JUnit tests for SDK-version permission selection and landscape sensor axis math (`≤ 300` lines per `.kt` file).
2. `nearby_match_transport.gd`: bridges `CarWarsNearby` signals to `MatchTransport` and auto-activates on Android hardware alongside `wireless_lobby`.

## Done when
- `./scripts/verify.sh` builds plugin `.aar` + `build/car-wars-debug.apk` with all JUnit & Godot tests green.
