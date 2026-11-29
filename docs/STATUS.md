# Car Wars — Status

Updated: 2026-11-29

## Current Phase

**Phase 0 — Bootstrap, Assets & Obtainium CI/CD.** Specs, 15 ADRs and **25 context-bounded task
briefs (`T-001`–`T-025`)** are complete; start at **T-001**.

## Spec Review Merge (2026-11-29, pass 1)

Consistency & feasibility pass over all specs (owner-approved defaults; change via new ADR):
- **Controls:** left half = throttle swipes, right half = fire, auto-throttle in `DRIVE`, tilt from
  `Input.get_gravity()`, tilt-off steer pads ([ADR 0011](decisions/0011-touch-zones-and-gravity-tilt.md)).
- **Netcode:** Guest predicts its own car, `100 ms` opponent buffer, counters for one-shots, explicit
  `SimClock`/`RealClock`, **2P spike at `v0.1.1` (T-008/T-009)** with a go/no-go gate
  ([ADR 0012](decisions/0012-netcode-prediction-clocks-and-early-spike.md)).
- **Toolchain:** exact pinned Godot version, Jolt, Android Gradle build, windowed screenshots
  ([ADR 0013](decisions/0013-pinned-toolchain-jolt-gradle-and-windowed-captures.md)).
- **Game design:** round start state, pickup rules, damage/TTK targets, exact Compactor behavior +
  fail-safes + simplified fallback, common arena contract, bot table, match tie/pause rules.
- **Roadmap:** realistic estimate, decision gates, scope cut-line.

## Pre-T-001 Technical Audit (2026-11-29, pass 2)

- **Engine:** time-scale rules (no per-tick impulses, sim time from scaled `delta`, never `0`),
  rays in `_integrate_forces`, fixed collision layers, start-of-tick ram velocities, physics
  interpolation, committed `.uid`/`.import`, T-001 engine spike test ([ADR 0002](decisions/0002-arcade-raycast-rigidbody-physics.md), [ADR 0001](decisions/0001-godot4-text-first-engine.md)).
- **Verification:** scene-based test runner (not `-s`), load-all-scripts, stderr scan, `--fixed-fps`,
  unit/sim tiers, bash 3.2 portability ([ADR 0006](decisions/0006-headless-verify-and-subsystem-boundaries.md)).
- **Context hygiene:** blob rule by array length, append-only shared files, `Public API` sections in
  subsystem `AGENTS.md`, arenas as `layout.json` ([ADR 0008](decisions/0008-context-hygiene-and-plugin-registries.md)).
- **Tuning:** JSON schema (not `.gd`), `sim`/`local` scopes, `sim_schema_hash` +
  `sim_defaults_hash`, Guest session = defaults + Host diff, `sim` read-only in 2P
  ([ADR 0009](decisions/0009-live-tuning-panel-and-json-patch.md)).
- **Android:** v2 plugin via `plugin.cfg` + `EditorExportPlugin` (no `.gdap`), versions aligned with
  the Gradle template, `android-env.sh`, `AndroidBridge`, manifest checks incl.
  `appCategory="game"`, corrected Nearby permission table, multicast lock, emulator NAT note
  ([ADR 0014](decisions/0014-godot-v2-android-plugin-and-gradle-build.md)).
- **Netcode:** per-tick batched inputs (≤ 28 B with `match_id_hash`), Host input queue +
  starvation-neutral fallback, input ownership (Guest throttle, Host boost meter), Nearby
  backpressure + adaptive degradation + bandwidth gate, `32 KB` payload limit, protocol/schema/default
  handshake hashes, stale packet/event rejection, slow-mo from the snapshot only, Compactor/prop/projectile
  rules on Guest ([ADR 0012](decisions/0012-netcode-prediction-clocks-and-early-spike.md)).
- **Authority from day one:** `Authority` + sim event schema in T-006; every feature task emits its
  events and extends the loopback test ([ADR 0015](decisions/0015-authority-and-sim-events-from-day-one.md)).
- **Releases:** semver-derived version codes, `versionName` without `v`, `--prerelease`, 3 secrets,
  full verify in `release.yml`, side-by-side debug package ([ADR 0010](decisions/0010-github-actions-releases-and-obtainium.md)).
- **Bug reports:** stored in the app-specific external dir so they are pullable from release builds
  ([ADR 0007](decisions/0007-ai-flight-recorder-and-screenshots.md)).
- **Tasks:** prototype car + sandbox with target car in T-007, sandbox bar enabled per feature,
  static barrels (Bass Quake detonates them), match/HUD and bot split (T-017/T-018), numbering
  now `T-001`–`T-025`.

## Key Workflows Locked In

- **GitHub Actions + Obtainium** (T-003, [ADR 0010](decisions/0010-github-actions-releases-and-obtainium.md)).
- **Live `TUNE` panel** with `COPY DIFF JSON` (T-004 & T-007, [ADR 0009](decisions/0009-live-tuning-panel-and-json-patch.md)).
- **Android haptic waveforms** via `HapticsDirector` (T-002 & T-005).
- **`COPY FOR AI` telemetry & context guardrails** ([ADR 0007](decisions/0007-ai-flight-recorder-and-screenshots.md), [ADR 0008](decisions/0008-context-hygiene-and-plugin-registries.md)).

## Waiting for Owner (when the task gets there)

- T-002: test phone model(s) (performance target); possibly manual Kenney kit download.
- T-003: 3 GitHub secrets (`CARWARS_KEYSTORE_BASE64`, `CARWARS_KEY_ALIAS`, `CARWARS_KEYSTORE_PASSWORD`).
- T-007: confirm tilt direction in both landscape orientations (`DBG` raw-gravity readout).
- T-009: two-phone Nearby probe + driving spike feedback (go/no-go gate).

## Next Up

1. **[T-001](tasks/T-001-godot-project-and-boundaries.md)** (`ready`) — pinned Godot CLI, Jolt, strict typing, scene test runner, engine spike & `check-boundaries.sh`.
2. **[T-002](tasks/T-002-assets-plugin-stub-and-apk.md)** (`queued`) — Kenney kits, Kotlin v2 plugin stub + `AndroidBridge`, Gradle env & APK export.
3. **[T-003](tasks/T-003-github-actions-and-obtainium.md)** (`queued`) — GitHub Actions `ci.yml` + signed `release.yml` for Obtainium.
