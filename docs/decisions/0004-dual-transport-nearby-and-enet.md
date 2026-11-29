# 0004 — Dual-Transport Wireless 2P (`NearbyMatchTransport` + `LanMatchTransport`) & Host-Authoritative Sync

- Status: Accepted (amended by 0012)
- Date: 2026-11-29

## Context

Two players in the same room must be able to connect two Android phones in 1 tap **without** a Wi-Fi
router, mobile hotspot, or internet connection. At the same time, AI agents developing on macOS or
testing on Android emulators need to run and verify 2-player multiplayer without physical Play
Services hardware.

## Decision

1. Define an abstract `MatchTransport` interface in `game/net/` with three implementations:
   - `NearbyMatchTransport`: wraps the `CarWarsNearby` Kotlin Godot v2 Android plugin
     (`Strategy.P2P_POINT_TO_POINT` in Google Play Services Nearby Connections).
   - `LanMatchTransport`: pure GDScript UDP broadcast discovery + `ENetMultiplayerPeer` for desktop
     Mac, Android emulators, and shared-Wi-Fi fallback.
   - `LoopbackMatchTransport`: deterministic in-memory transport with configurable jitter/drop for
     headless CLI tests.
2. Use **1-tap connection** (no PIN) into a shared Lobby where each player independently selects any
   vehicle (mirror matches allowed with P1/P2 paint trim) and Host selects the Arena.
3. Run **Host-Authoritative 60 Hz physics** on Host, sending `30 Hz` binary `InputPacket` from Guest
   and `30 Hz` binary `StateSnapshotPacket` (including `u32 intact_props_bitmask` for explosive
   barrels & breakable guardrails) + reliable JSON combat events from Host.

## Consequences

- Zero-router 1-tap pairing works anywhere on physical Android phones.
- Full 2-player multiplayer is 100% testable headlessly (`LoopbackMatchTransport`) and locally
  across two desktop/emulator instances (`LanMatchTransport`).

## How to verify it still holds

- Headless test in `game/tests/` runs a complete 2-player round over `LoopbackMatchTransport`
  including barrel destruction, weapon pickups, damage, and round victory.
