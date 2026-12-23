# 0026 — LAN discovery by unicast probe (iPhone 2P)

- Status: Accepted
- Date: 2026-12-23

## Context

LAN discovery (ADR 0004) relies on UDP broadcast. iOS neither sends nor delivers broadcasts without
Apple's multicast entitlement, which needs a paid account and Apple's approval.

## Decision

1. While scanning, the Guest also sends a small unicast probe to every address of its own `/24`
   (UDP 47777, 8 per frame, 1.5 s pause between sweeps). The Host listens on 47777 and answers a
   probe with its normal beacon. Pure GDScript, all platforms, both directions.
2. Broadcast beacons stay, so older builds and larger subnets work as before between Androids.
3. Cellular / VPN interfaces are skipped, also when showing the Host's own IP.
4. The iOS preset declares `NSLocalNetworkUsageDescription`; the player must allow local network.

## Consequences

- An iPhone pairs automatically only with builds that contain this change; "Join IP" is the fallback.
- Subnets wider than `/24` are only partly probed.
- Still out of scope on iPhone: Nearby (no router) and Face-Cam. Workaround: a phone hotspot.

## How to verify it still holds

`test_probe_finds_a_host_without_broadcast`, `test_sweep_targets` in
`tests/net_real/test_lan_discovery.gd`; on a phone: 2P -> Host / Find Host on the same Wi-Fi.
