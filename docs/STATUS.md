# Car Wars — Status

Updated: 2026-11-29

## Current Phase

**Phase 0 — Bootstrap, Assets & Obtainium CI/CD**
All specifications, constitution files, 10 ADRs, and **22 small-context MVP task briefs (`T-001`–`T-022`)**
are complete and ready to start at **T-001**.

## Key Workflows Locked In

- **GitHub Actions + Obtainium (`T-003`, [ADR 0010](decisions/0010-github-actions-releases-and-obtainium.md)):**
  Pushing `v*` tags (`v0.1.0`, `v0.2.0`, `v0.3.0`, `v1.0.0`) builds a signed `car-wars-vX.Y.Z.apk`
  on GitHub Releases for 1-tap **Obtainium** phone updates.
- **Live Game-Feel `TUNE` Panel (`T-004` & `T-007`, [ADR 0009](decisions/0009-live-tuning-panel-and-json-patch.md)):**
  All physics, gyro, camera, slow-mo, vehicle, and weapon numbers live in `default_tuning.json`,
  adjustable live on the phone with 1-tap **`COPY DIFF JSON`** export back to AI agents.
- **Multi-Layered Android HD Haptics (`T-002` & `T-005`):** Native Android `VibrationEffect`
  waveforms (swipe gear-ticks, Boost kick, gunfire recoil, `"INCOMING!"` heartbeat, 4-wave Compactor
  crunch, and Slow-Mo explosion rumble) live-tunable in `TUNE` right from `v0.1.0`.
- **AI Telemetry & Context Guardrails ([ADR 0007](decisions/0007-ai-flight-recorder-and-screenshots.md), [ADR 0008](decisions/0008-context-hygiene-and-plugin-registries.md)):**
  1-tap **`COPY FOR AI`** bug reports + hard caps (`.gd` ≤ `300` lines, `.tscn` ≤ `250` lines, zero inline blobs).

## Next Up

1. **[T-001](tasks/T-001-godot-project-and-boundaries.md)** (`ready`) — Godot 4 CLI, strict typing, `run_tests.gd` & `check-boundaries.sh`.
2. **[T-002](tasks/T-002-assets-plugin-stub-and-apk.md)** (`queued`) — CC0 Kenney kits (`garbage-truck.glb`), Kotlin plugin stub & APK export.
3. **[T-003](tasks/T-003-github-actions-and-obtainium.md)** (`queued`) — GitHub Actions `ci.yml` + signed `release.yml` for Obtainium.
