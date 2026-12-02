# T-009 — Minimal Nearby Path, Permission Gate & RTT/Throughput Probe (Go/No-Go Gate)

- **Status:** done (2026-12-02) — owner confirmed the 2-phone Nearby check on Nothing Phone 4a Pro + Pixel 8, gate 1 = go ([ADR 0021](../decisions/0021-nearby-go-decision-gate-1.md)) (Nearby plugin, `NearbyMatchTransport`, `LanDiscovery` & 1-tap UI shipped 2026-12-01)
- **Read first (context budget):** [specs/networking.md](../../specs/networking.md) (§1.1, §1.2, §2 bandwidth gate, §5, §6), [ADR 0014](../decisions/0014-godot-v2-android-plugin-and-gradle-build.md), `android-plugin/AGENTS.md`, `game/net/AGENTS.md`, `game/platform/AGENTS.md`
- **Touch ONLY:** `android-plugin/`, `game/addons/carwars_nearby/`, `game/platform/android_bridge.gd`, `game/net/nearby_match_transport.gd`, `game/ui/net_spike.tscn` (+ `.gd`), `scripts/two-phone-probe.sh`, `scripts/check-manifest.sh`
- **Subsystems:** `android-plugin/` (+ bridge), `net/`

## Goal
Measure the real Nearby Connections link on the owner's two phones before building combat, with
realistic payload sizes and rates. Measurement first — no adaptive tuning yet (that is T-024).

## Requirements
1. Plugin: `startAdvertising` (endpoint name `"<Nickname>|<host_instance_id>"`), `startDiscovery`,
   `connectToHost`, auto-accept on both sides, `sendPacket(bytes, reliableOnly)` with the
   **in-flight counter + drop rule** (§5.1: decrement on `SUCCESS`, `FAILURE`, **and `CANCELED`**,
   reset on `peer_connected` / `peer_disconnected`), `getInFlightPayloads`, `disconnect`, signals
   incl. `bandwidth_changed`; callbacks via `runOnRenderThread`. Every Nearby callback is also
   logged to logcat with tag `CarWarsNearby`.
2. Permission gate: pure `requiredPermissions(sdkInt)` (JUnit for API 26–36) per the §6 table
   (verify against current Nearby docs, record sources in `android-plugin/AGENTS.md`),
   `hasWirelessPermissions` / `requestWirelessPermissions`, `isLocationEnabled`,
   `isBluetoothEnabled`, `isWifiEnabled`, `requestEnableBluetooth`.
3. `NearbyMatchTransport` implementing `MatchTransport` on `connection_fsm` (T-008a), incl.
   `PERMISSION_GATE` and the host-list-empty trigger (`Retry`, `Join by IP`, `Help`).
4. Probe (in `net_spike`): 60 s at **realistic load** — Host → Guest `30 Hz` × `419 B`, Guest →
   Host `30 Hz` × `28 B` → input-echo RTT p50 / p95 / max, jitter, in-flight max, drop %,
   bandwidth changes and **time to `HIGH`**; run **twice: `BYTES` vs one long-lived
   `Payload.fromStream` per direction**; result block copyable via `COPY FOR AI`.
5. `scripts/two-phone-probe.sh`: with both phones on ADB — install the debug APK on both, launch
   with an autostart extra (`host` / `guest`), wait, pull both probe reports and logcat into
   `.bug-reports/probe/`. Lets an agent iterate on the Kotlin code without the owner typing.

## Done when
- `./scripts/verify.sh` green and APK installs. **Owner step:** run the probe (script or by hand)
  + the T-008c checklist over Nearby and paste the reports. Then write the go/no-go ADR: keep the
  design or choose a fallback (roadmap Decision Gates); record `BYTES` vs `STREAM`, the observed
  `BandwidthInfo` semantics, and real-device permission results **for the phones actually used**.
  Report **ready to tag `v0.1.1`**. Until then: `waiting for owner: 2-phone probe` and proceed
  LAN-first with T-010+.
