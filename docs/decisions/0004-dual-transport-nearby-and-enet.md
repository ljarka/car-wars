# 0004 — Dual-Transport Wireless 2P (`NearbyMatchTransport` + `LanMatchTransport`) & Host-Authoritative Sync

- Status: Accepted (revised 2026-11-29; amended by ADR 0012 — Guest prediction, and ADR 0015 — authority built early)
- Date: 2026-11-29

## Context

Two players in the same room must connect two Android phones in 1 tap **without** a Wi-Fi router,
hotspot, or internet. AI agents developing on macOS or Android emulators must also run and verify
2-player multiplayer without physical Play Services hardware.

## Decision

1. Abstract `MatchTransport` (`game/net/`) with three implementations:
   - `NearbyMatchTransport`: `CarWarsNearby` Kotlin plugin, Nearby Connections
     `Strategy.P2P_POINT_TO_POINT`. All payloads are reliable + ordered, so it adds **send-side
     backpressure** for the fast path (specs/networking.md).
   - `LanMatchTransport`: UDP broadcast discovery + `ENetMultiplayerPeer` for desktop, phones on the
     same Wi-Fi/hotspot, and emulator ↔ desktop (manual IP; two emulators cannot discover each other
     because each sits behind its own NAT).
   - `LoopbackMatchTransport`: deterministic in-memory transport with latency/jitter/drop for tests.
2. **1-tap connection** (no PIN) into a shared Lobby; each player picks any vehicle (mirror matches
   allowed, P1/P2 trim), Host picks the arena.
3. **Host-Authoritative** simulation at 60 ticks/s. Guest sends per-tick inputs (batched, redundant)
   and receives `30 Hz` binary `StateSnapshotPacket`s (incl. `u64 intact_props_bitmask`) + reliable
   JSON combat events. Exact wire format: specs/networking.md.
4. Guest predicts its own car (ADR 0012). Everything else on Guest is presentation of Host data.

## Consequences

- Zero-router pairing on phones; full 2P testable headlessly (Loopback) and across two desktop
  instances (LAN).
- Gameplay code must never assume it is the authority — enforced from the first gameplay task by
  ADR 0015, not retrofitted at the end.

## How to verify it still holds

- `game/tests/sim/test_loopback_*.gd` run 2-player sessions over lossy `LoopbackMatchTransport`;
  each gameplay feature task extends them (weapons, pickups, props, compactor, slow-mo, round end).
