# T-006b — `DBG` Overlay, 1-Tap `COPY FOR AI` & `pull-bug-report.sh`

- **Status:** in progress (Claude Code, 2026-11-30)
- **Read first (context budget):** [docs/debug-protocol.md](../debug-protocol.md), [ADR 0007](../decisions/0007-ai-flight-recorder-and-screenshots.md), `game/core/AGENTS.md` (`FlightRecorder`), `game/platform/AGENTS.md`, `game/ui/AGENTS.md`
- **Touch ONLY:** `game/ui/debug_overlay.gd`, `game/ui/debug_overlay.tscn`, `scripts/pull-bug-report.sh`, `game/tests/unit/test_debug_overlay.gd`, shared files

## Goal
The toggleable `DBG` overlay and the 1-tap `COPY FOR AI` Markdown + PNG exporter — the owner's
bug-report channel for every later phone playtest.

## Requirements
1. `debug_overlay.tscn` + `.gd` (`F3` / 3-finger tap while `controls.debug_gestures` is on): FPS,
   Screen/Arena ID, Net/RTT placeholder, tilt raw gravity + display rotation + alignment flag,
   throttle, last-12 events, category chips, and a `TUNE` pill placeholder (wired in T-007b).
2. **`COPY FOR AI`**: `DisplayServer.clipboard_set` + `.md` & `.png` written to
   `AndroidBridge.get_external_files_dir()/bug_reports/` on Android, `user://bug_reports/`
   elsewhere; keeps the newest 20 pairs. Snippet format per docs/debug-protocol.md §4.
3. `scripts/pull-bug-report.sh [--package …]`: pulls the newest `.md` + `.png` from
   `/sdcard/Android/data/<package>/files/bug_reports/` into `.bug-reports/latest/`; clear message
   when no device or no report exists.
4. Tests: overlay toggles, report file rotation (keeps 20), snippet contains canonical IDs.
5. Capture the overlay with `./scripts/capture-scene.sh` and inspect the PNG (readable at phone
   size, inside the safe area).

## Done when
- `./scripts/verify.sh --quick` green; `COPY FOR AI` copies valid Markdown on desktop.
