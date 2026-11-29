# T-009 — Minimal Nearby Path + Critical Hardening + RTT/Throughput Probe (Go/No-Go Gate)

- **Status:** queued (after T-008)
- **Read first (context budget):** [specs/networking.md](../../specs/networking.md) (§1.1, §1.2, §4, §5, §6), [ADR 0012](../decisions/0012-netcode-prediction-clocks-and-early-spike.md), [ADR 0014](../decisions/0014-godot-v2-android-plugin-and-gradle-build.md), `android-plugin/AGENTS.md`, `game/net/AGENTS.md`, `game/platform/AGENTS.md`
- **Touch ONLY:** `android-plugin/`, `game/addons/carwars_nearby/`, `game/platform/android_bridge.gd`, `game/net/nearby_match_transport.gd`, `game/ui/net_spike.tscn` (+ `.gd`), `scripts/check-manifest.sh` (permission set)
- **Subsystems:** `android-plugin/` (+ bridge), `net/`

## Goal
Measure the real Nearby Connections link on the owner's two phones before building combat, with
realistic payload sizes and rates, **and** land the critical permissions/lifecycle hardening that
cannot wait until late-phase integration.

## Requirements
1. Plugin: `startAdvertising`, `startDiscovery`, `connectToHost`, auto-accept on both sides,
   `sendPacket(bytes, reliableOnly)` with the **in-flight counter + drop/adaptive rule** (§5.1:
   decrement on `SUCCESS`, `FAILURE`, **and `CANCELED`**, reset to `0` on `peer_connected` /
   `peer_disconnected`), `getInFlightPayloads`, `disconnect`, `hasWirelessPermissions` /
   `requestWirelessPermissions` / `isLocationEnabled` per the §6 table (verify against current
   Nearby docs, record sources in `android-plugin/AGENTS.md`), signals incl. `bandwidth_changed`;
   callbacks via `runOnRenderThread`.
2. Permission/lifecycle matrix tests (JUnit + integration): API 30, 31/32, and 33+; includes
   deny-then-grant, permanently denied, background/resume, and location-off (API ≤ 32).
3. All Nearby/BT/Location permissions live **exclusively** in
   `android-plugin/src/main/AndroidManifest.xml` (with `maxSdkVersion` and
   `usesPermissionFlags="neverForLocation"` per §6 — never in `export_presets.cfg`);
   `check-manifest.sh` asserts the exact merged manifest set.
4. `NearbyMatchTransport` implementing `MatchTransport` with FSM states from §1.2, adaptive
   `send_fast` degradation/recovery, and explicit `host-list-empty` UX trigger (`Retry`, `Join by IP`,
   `Help`) when scan has no hosts after the timeout.
5. Probe: 60 s at **realistic load** — Host → Guest `30 Hz` × `405 B`, Guest → Host `30 Hz` × `28 B`,
   plus `ping`/`pong` → p50 / p95 / max RTT, jitter, in-flight max, drop %, bandwidth changes,
   degrade-step transitions, time to `HIGH`; result block copyable via `COPY FOR AI`.
6. Tag `v0.1.1` once green.

## Done when
- `./scripts/verify.sh` green and APK installs. **Owner step:** run the probe + drive spike on two
  phones and paste the report. Then write the go/no-go result into an ADR (keep design, or choose a
  fallback per roadmap Decision Gates). Until then: `waiting for owner: 2-phone probe` and proceed
  LAN-first with T-010+.
