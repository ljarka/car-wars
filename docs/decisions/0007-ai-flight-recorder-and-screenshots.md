# 0007 — In-Game AI Flight Recorder (`COPY FOR AI`) & Automated `README.md` Screenshots

- Status: Accepted (amended by 0013; revised 2026-11-29: report storage reachable on release builds)
- Date: 2026-11-29

## Context

Two workflows made *Picfort* and *compose-cast* productive with AI agents:
1. **Debug reference IDs & diagnostic dumps:** describing a 3D physics, tilt, or multiplayer glitch in
   words is slow. A 1-tap copy of coordinates, velocities, input state, canonical IDs, and recent
   events turns vague reports into deterministic fixes.
2. **Code-generated `README.md` screenshots** catch visual regressions and show the live state.

Two platform facts constrain the design:
- `user://` on Android is internal storage; `adb shell run-as` only works for *debuggable* builds, so
  reports stored there cannot be pulled from the signed Obtainium build.
- `--headless` uses a dummy renderer: viewport images are empty. Screenshots need a real GPU driver.

## Decision

1. **`FlightRecorder` & `DBG` overlay ([docs/debug-protocol.md](../debug-protocol.md)):**
   - 150-event pre-allocated ring buffer (`game/core/flight_recorder.gd`) fed by `Authority` sim
     events (ADR 0015) plus input/net/error hooks, using canonical IDs (`veh:*`, `wpn:*`, `arena:*`…).
   - `DBG` overlay (`F3` / 3-finger tap / Settings) with **`COPY FOR AI`** (also in Pause): Markdown to
     clipboard + `report_<ts>.md` / `.png` written to the **bug-report directory**:
     Android → app-specific external dir `AndroidBridge.get_external_files_dir() + "/bug_reports"`
     (`/sdcard/Android/data/<package>/files/bug_reports/`, no permission needed, `adb pull`-able on
     release builds); desktop → `user://bug_reports/`.
   - `./scripts/pull-bug-report.sh [--package io.carwars.game|io.carwars.game.debug]` pulls the newest
     pair into `.bug-reports/latest/`.
2. **Agent eyes from day one (`./scripts/capture-scene.sh <scene> <out.png>`, T-001):** a generic
   windowed single-scene capture (macOS, `--rendering-method mobile`, `--fixed-fps 60`, N warm-up
   frames) writing to the gitignored `.captures/`. Every task that creates or changes a 3D scene
   or UI captures it and the agent inspects the PNG before marking done — agents never author
   visuals blind.
3. **Automated README screenshots (`./scripts/capture-screenshots.sh`, T-021, built on the same capture scene):**
   - Runs `game/tests/capture/capture_readme_screenshots.tscn` **with a real renderer** (windowed on
     macOS, `--rendering-method mobile`), fixed seed, fixed camera poses, `--fixed-fps 60`, writing
     `docs/screenshots/*.png` (`1280x720`).
   - Not part of CI (no GPU). Optional Linux path: `xvfb-run` + Mesa lavapipe (documented, not required).
   - Every visual task re-runs it on the Mac and the agent inspects the PNGs before committing.

## Consequences

- Reporting a bug from a phone = one tap + paste, from any build type.
- Screenshots are a local (Mac) step; CI never claims to verify visuals.

## How to verify it still holds

- `tests/unit/test_flight_recorder.gd` checks Markdown format, canonical IDs, and ring bounds.
- `capture-screenshots.sh` fails if any PNG is missing, smaller than 20 KB, or single-colored.
