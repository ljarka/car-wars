# T-006 — `FlightRecorder`, `DBG` Overlay & 1-Tap `COPY FOR AI`

- **Status:** queued (after T-005)
- **Read first (context budget):** [docs/debug-protocol.md](../debug-protocol.md), [ADR 0007](../decisions/0007-ai-flight-recorder-and-screenshots.md)
- **Touch ONLY:** `game/core/flight_recorder.gd`, `game/ui/debug_overlay.gd`, `game/ui/debug_overlay.tscn`, `scripts/pull-bug-report.sh`, `game/tests/test_flight_recorder.gd`

## Goal
Add the 150-event `FlightRecorder` ring buffer, toggleable `DBG` overlay (`F3` / 3-finger tap when "Debug gestures" is enabled), and
1-tap `COPY FOR AI` diagnostic Markdown + PNG exporter.

## Requirements
1. `FlightRecorder`: pre-allocated 150-entry circular buffer (`[INP]`, `[PHY]`, `[WPN]`, `[VFX]`, `[NET]`, `[ERR]`) + `format_markdown_report(category, snapshot_dict)` matching [docs/debug-protocol.md](../debug-protocol.md).
2. `debug_overlay.tscn` + `.gd`: live FPS, Screen/Arena ID, Net/RTT, Gyro/Throttle, last-12 event log, category chips, and **`COPY FOR AI`** button (`DisplayServer.clipboard_set` + writes `user://bug_reports/report_<ts>.md` & `.png`).
3. `scripts/pull-bug-report.sh`: pulls latest `.md` + `.png` via `adb` into `.bug-reports/latest/`.
4. Headless `test_flight_recorder.gd` asserting ring wraparound and Markdown output format.

## Done when
- `./scripts/verify.sh --quick` green; `COPY FOR AI` copies valid Markdown to clipboard.
