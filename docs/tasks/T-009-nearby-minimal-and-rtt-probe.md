# T-009 — Minimal Nearby Path + Backpressure + RTT/Throughput Probe (Go/No-Go Gate)

- **Status:** queued (after T-008)
- **Read first (context budget):** [specs/networking.md](../../specs/networking.md) (§1.1, §5, §6), [ADR 0012](../decisions/0012-netcode-prediction-clocks-and-early-spike.md), [ADR 0014](../decisions/0014-godot-v2-android-plugin-and-gradle-build.md), `android-plugin/AGENTS.md`, `game/net/AGENTS.md`, `game/platform/AGENTS.md`
- **Touch ONLY:** `android-plugin/`, `game/addons/carwars_nearby/`, `game/platform/android_bridge.gd`, `game/net/nearby_match_transport.gd`, `game/ui/net_spike.tscn` (+ `.gd`), `game/export_presets.cfg` (runtime permissions), `scripts/check-manifest.sh` (permission set)
- **Subsystems:** `android-plugin/` (+ bridge), `net/`

## Goal
Measure the real Nearby Connections link on the owner's two phones before building combat, with
realistic payload sizes and rates, and prove the T-008 driving spike works over it.

## Requirements
1. Plugin: `startAdvertising`, `startDiscovery`, `connectToHost`, auto-accept on both sides,
   `sendPacket(bytes, reliableOnly)` with the **in-flight counter + drop rule** (§5.1),
   `getInFlightPayloads`, `disconnect`, `hasWirelessPermissions` / `requestWirelessPermissions` /
   `isLocationEnabled` per the §6 table (verify against current Nearby docs, record sources in
   `android-plugin/AGENTS.md`), signals incl. `bandwidth_changed`; callbacks via `runOnRenderThread`.
   JUnit tests: permission set per API level, in-flight counter, frame prefixing.
2. Merged manifest = exactly the §6 permission set (`maxSdkVersion`s included); `check-manifest.sh`
   asserts it.
3. `NearbyMatchTransport` implementing `MatchTransport` (`send_fast` honors backpressure, drops
   logged `[NET] backpressure_drop`); `net_spike.tscn` gets a `Nearby` mode with a host list.
4. Probe: 60 s at **realistic load** — Host → Guest `30 Hz` × `365 B`, Guest → Host `30 Hz` × `24 B`,
   plus `ping`/`pong` → p50 / p95 / max RTT, jitter, in-flight max, drop %, bandwidth changes,
   time to `HIGH`; result block copyable via `COPY FOR AI`.
5. Tag `v0.1.1` once green.

## Done when
- `./scripts/verify.sh` green and APK installs. **Owner step:** run the probe + drive spike on two
  phones and paste the report. Then write the go/no-go result into an ADR (keep design, or choose a
  fallback per roadmap Decision Gates). Until then: `waiting for owner: 2-phone probe`.
