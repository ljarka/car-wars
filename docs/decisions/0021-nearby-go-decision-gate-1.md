# 0021 — Go/No-Go Gate 1: Keep Nearby Connections as the 2P Transport

- Status: Accepted (owner sign-off, 2026-12-02)
- Date: 2026-12-02

## Context

The roadmap's gate 1 (after T-009, `v0.1.1`) asks whether Guest-side driving with prediction over
Nearby Connections feels good enough on real phones, or whether a fallback (LAN-over-hotspot as
primary, lower snapshot rate, deeper prediction) must be chosen before Phase 2.
T-009 shipped the `CarWarsNearby` plugin (`NearbyController.kt`), `NearbyMatchTransport`,
`LanDiscovery` and the 1-tap UI on 2026-12-01.

## Decision

**Go: keep the design of ADR 0004 / ADR 0012 unchanged.** The owner tested 2P on two phones —
**Nothing Phone 4a Pro** and **Google Pixel 8** — and reported "it works". No fallback is needed.

- Payload type stays **`BYTES`** (`Payload.fromBytes`, as shipped in T-009); `STREAM` is not used.
- Numbers from the probe (RTT p95, backpressure drop rate, `BandwidthInfo` quality) and
  real-device permission details were **not recorded**; the sign-off is qualitative.

## Consequences

- Nearby is accepted as the primary 2P path; releases may claim Nearby support from `v0.1.1`.
- Because no numbers were recorded, the gate-1 thresholds (`RTT p95 > 150 ms`, drops `> 5%`) are
  re-checked at gate 2 (T-013b): measure RTT and drops over Nearby there (the `two-phone-probe.sh`
  named in the roadmap was never written; the DBG overlay's `COPY FOR AI` report is the fallback)
  and record them in that task's hand-off. If combat over Nearby breaches them, write a fallback ADR then.

## How to verify it still holds

`./scripts/verify.sh` (net + loopback tests) stays green, and the T-013b two-device combat
checklist passes on the same two phones.
