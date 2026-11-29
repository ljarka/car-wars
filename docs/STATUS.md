# Car Wars — Status

Updated: 2026-11-29

## Current Phase

**Phase 0 — Bootstrap, Assets & Obtainium CI/CD.** Specs, 13 ADRs and **24 context-bounded task
briefs (`T-001`–`T-024`)** are complete; start at **T-001**.

## Spec Review Merge (2026-11-29)

Consistency & feasibility pass over all specs (owner-approved defaults; change via new ADR):
- **Controls:** left half = throttle swipes, right half = fire, auto-throttle in `DRIVE`, tilt from
  `Input.get_gravity()`, tilt-off steer pads ([ADR 0011](decisions/0011-touch-zones-and-gravity-tilt.md)).
- **Netcode:** Guest predicts its own car, `100 ms` opponent buffer, 12-byte input packet with
  counters, explicit `SimClock`/`RealClock`, **2P spike moved to `v0.1.1` (T-008/T-009)** with a
  go/no-go gate ([ADR 0012](decisions/0012-netcode-prediction-clocks-and-early-spike.md)).
- **Toolchain:** exact pinned Godot version, Jolt, Android Gradle build, windowed screenshots
  ([ADR 0013](decisions/0013-pinned-toolchain-jolt-gradle-and-windowed-captures.md)).
- **Game design:** round start state, pickup rules, rebalanced damage with TTK targets, exact
  Compactor behavior + fail-safes + simplified fallback, common arena contract (`layout.json`,
  ≤ 48 props, waypoint graph), bot difficulty table, match tie/pause rules, haptics, quality preset.
- **Roadmap:** realistic estimate `~120–235 h`, decision gates, and a scope cut-line.

## Key Workflows Locked In

- **GitHub Actions + Obtainium** (T-003, [ADR 0010](decisions/0010-github-actions-releases-and-obtainium.md)).
- **Live `TUNE` panel** with `COPY DIFF JSON` (T-004 & T-007, [ADR 0009](decisions/0009-live-tuning-panel-and-json-patch.md)).
- **Android haptic waveforms** via `HapticsDirector` (T-002 & T-005).
- **`COPY FOR AI` telemetry & context guardrails** ([ADR 0007](decisions/0007-ai-flight-recorder-and-screenshots.md), [ADR 0008](decisions/0008-context-hygiene-and-plugin-registries.md)).

## Waiting for Owner (when the task gets there)

- T-002: test phone model(s) (performance target); possibly manual Kenney kit download.
- T-003: `CARWARS_KEYSTORE_*` GitHub secrets.
- T-009: two-phone Nearby RTT probe + driving spike feedback (go/no-go gate).

## Next Up

1. **[T-001](tasks/T-001-godot-project-and-boundaries.md)** (`ready`) — pinned Godot CLI, Jolt, strict typing, `run_tests.gd` & `check-boundaries.sh`.
2. **[T-002](tasks/T-002-assets-plugin-stub-and-apk.md)** (`queued`) — Kenney kits, Kotlin plugin stub + haptics, Gradle build & APK export.
3. **[T-003](tasks/T-003-github-actions-and-obtainium.md)** (`queued`) — GitHub Actions `ci.yml` + signed `release.yml` for Obtainium.
