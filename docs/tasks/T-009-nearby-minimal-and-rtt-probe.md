# T-009 — Minimal Nearby Plugin + RTT Probe (Go/No-Go Gate)

- **Status:** queued (after T-008)
- **Read first (context budget):** [specs/networking.md](../../specs/networking.md) (§1.1, §5, §6), [ADR 0012](../decisions/0012-netcode-prediction-clocks-and-early-spike.md), `android-plugin/AGENTS.md`, `game/net/match_transport.gd`
- **Touch ONLY:** `android-plugin/`, `game/addons/carwars_nearby/`, `game/net/nearby_match_transport.gd`, `game/ui/net_spike.tscn` (+ `.gd`), `game/export_presets.cfg` (permissions)

## Goal
Measure the real Nearby Connections link on the owner's two phones before building combat, and
prove the T-008 driving spike works over it.

## Requirements
1. Plugin: `startAdvertising`, `startDiscovery`, `connectToHost`, auto-accept, `sendPacket`,
   `disconnect`, signals incl. `bandwidth_changed`; runtime permissions for API 26–36 (§6).
   JUnit tests for pure Kotlin helpers (permission set per API level, frame prefixing).
2. `NearbyMatchTransport` implementing `MatchTransport`; `net_spike.tscn` gets a `Nearby` mode
   with a host list.
3. RTT probe: 60 s of `ping`/`pong` at 30 Hz → shows p50 / p95 / max RTT, jitter, bandwidth quality
   changes; result block copyable via `COPY FOR AI`.
4. Tag `v0.1.1` once green.

## Done when
- `./scripts/verify.sh` green and APK installs. **Owner step:** run the probe + drive spike on two
  phones and paste the report. Then write the go/no-go result into an ADR (keep design, or choose a
  fallback per roadmap Decision Gates). Until then: `waiting for owner: 2-phone probe`.
