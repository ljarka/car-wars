# T-006 — `Authority` & Sim Event Schema, `FlightRecorder`, `DBG` Overlay & 1-Tap `COPY FOR AI`

- **Status:** queued (after T-005)
- **Read first (context budget):** [docs/debug-protocol.md](../debug-protocol.md), [ADR 0007](../decisions/0007-ai-flight-recorder-and-screenshots.md), [ADR 0015](../decisions/0015-authority-and-sim-events-from-day-one.md), [specs/networking.md](../../specs/networking.md) §4.1 (event list), `game/core/AGENTS.md`, `game/platform/AGENTS.md`
- **Touch ONLY:** `game/sim/authority.gd`, `game/sim/haptics_director.gd` (connect `Authority.sim_event`), `game/core/sim_event_schema.gd`, `game/core/flight_recorder.gd`, `game/ui/debug_overlay.gd`, `game/ui/debug_overlay.tscn`, `scripts/pull-bug-report.sh`, `scripts/check-boundaries.sh` (authority UI/input ban), `game/tests/unit/test_flight_recorder.gd`, `game/tests/unit/test_sim_events.gd`, shared files

## Goal
The authority model every later gameplay task builds on, plus the 150-event `FlightRecorder`,
toggleable `DBG` overlay, and 1-tap `COPY FOR AI` Markdown + PNG exporter.

## Requirements
1. `Authority` autoload (ADR 0015): `is_authority`, `local_slot`, `emit(kind, data)` → `sim_event`;
   debug builds validate `data` against `sim_event_schema.gd` (all kinds from networking §4.1, with
   field names/types). `check-boundaries.sh` bans calls to mutation APIs (`apply_damage`, `set_hp`,
   `consume_pickup`, `destroy_prop`, `add_charges`, `SlowMoDirector.request`) from `game/ui/` and
   `game/input/` (simple bash-3.2 grep; runtime `assert(Authority.is_authority)` guards the APIs
   themselves). Connect `HapticsDirector` to `Authority.sim_event`.
2. `FlightRecorder` (`RefCounted`, owned by a tiny autoload or the overlay): pre-allocated 150-entry
   ring (`[INP]`, `[PHY]`, `[WPN]`, `[VFX]`, `[NET]`, `[ERR]`) fed by `Authority.sim_event`, input,
   and error hooks; `format_markdown_report(category, snapshot)` matching docs/debug-protocol.md.
3. `debug_overlay.tscn` + `.gd` (`F3` / 3-finger tap when "Debug gestures" is on): FPS, Screen/Arena
   ID, Net/RTT placeholder, tilt raw gravity + orientation + alignment flag, throttle, last-12 events,
   category chips, **`COPY FOR AI`** (`DisplayServer.clipboard_set` + `.md` & `.png` written to
   `AndroidBridge.get_external_files_dir()/bug_reports/` on Android, `user://bug_reports/` elsewhere;
   keeps newest 20), and a `TUNE` pill placeholder (wired in T-007).
4. `scripts/pull-bug-report.sh [--package …]`: pulls the newest `.md` + `.png` from
   `/sdcard/Android/data/<package>/files/bug_reports/` into `.bug-reports/latest/`.
5. Tests: ring wraparound, Markdown format with canonical IDs, schema validation accepts/rejects,
   `HapticsDirector` and `FlightRecorder` receive an emitted event.

## Done when
- `./scripts/verify.sh --quick` green; `COPY FOR AI` copies valid Markdown on desktop; the guard rule
  catches a deliberately unguarded mutation (checked, then reverted).
