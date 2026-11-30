# T-007b — Live **`TUNE` Panel** (`COPY DIFF JSON`, `PASTE JSON`, Sandbox Bar)

- **Status:** done (Claude Code, 2026-11-30)
- **Read first (context budget):** [docs/tuning-panel.md](../tuning-panel.md), [ADR 0009](../decisions/0009-live-tuning-panel-and-json-patch.md), `game/config/AGENTS.md`, `game/ui/AGENTS.md`, `game/arenas/AGENTS.md` (sandbox API)
- **Touch ONLY:** `game/ui/tuning_panel.gd`, `game/ui/tuning_panel.tscn`, `game/ui/tuning_row.tscn`, `game/ui/debug_overlay.gd` (wire the `TUNE` pill), `game/arenas/sandbox/sandbox.gd` (register sandbox actions), `game/tests/unit/test_tuning_panel.gd`, shared files

## Goal
The schema-driven **`TUNE` drawer (`ui:tuning_panel`)** so the owner tunes game feel on the phone
and hands the delta JSON to an agent.

## Requirements
1. `tuning_panel.tscn` + `.gd` (from `DBG` `TUNE` pill, `F4`, sandbox Pause):
   - Tabs generated from schema categories; rows from `tuning_row.tscn` (slider/toggle, `-`/`+`,
     value, amber `*`, `↺`); values quantized to `step`; `sim` categories read-only when
     `Authority` reports a 2P session.
   - `COPY DIFF JSON`, `PASTE JSON` (all-or-nothing, lists rejected keys), `RESET TAB`, `RESET ALL`.
2. Sandbox bar per docs/tuning-panel.md §2: reads callbacks registered with
   `Tuning.register_sandbox_action(id, callable)` so later tasks enable `CYCLE WEAPON`,
   `REFILL SPECIAL`, and `TOGGLE BOT AI` without editing `tuning_panel.gd`; this task registers
   `REFILL BOOST` and `DUMMY: IDLE / CIRCLE` (unregistered buttons stay disabled).
3. Tests: row count matches schema, edit → diff contains exactly the key, paste rejects bad
   patches, `RESET ALL` clears, a pasted value with excess precision is quantized.
4. Capture the panel with `./scripts/capture-scene.sh`; inspect (thumb-sized controls, no overflow).

## Done when
- `./scripts/verify.sh` green; APK on the phone: drive, tune, copy diff, `COPY FOR AI`.
  (`v0.1.0` is tagged after the look-dev slice, T-007c.)

## Hand-off notes (2026-11-30)
- The panel is an **autoload scene** (`TuningPanel`, layer 110 above `DBG`). Rows are built once
  for every schema key (`net` only in debug builds) and refresh on `Tuning.tuning_changed`.
- `COPY DIFF JSON` wraps `Tuning.export_diff_json()` in the docs' `car_wars_tuning_patch`
  envelope (`app_version`, both hashes, `changes`); `PASTE JSON` accepts the envelope or a bare
  key map and goes through `Tuning.import_patch_json` (all-or-nothing, quantized).
- Tab labels come from `TUNE_TAB_<CATEGORY>` keys (a test fails if a schema category has none);
  new tuning categories need that key. Sandbox-bar slot ids are fixed in `SANDBOX_SLOTS`
  (`cycle_weapon` T-010/T-011, `refill_special` T-013, `toggle_bot` T-018 just register them).
- Also touched: `sandbox_pause.tscn/.gd` (`TUNE` button) — the Pause entry point needed a button.
- **Known issue for a follow-up (input owner):** `PlayerInputController._input` sees touches on
  UI buttons too (logged `[INP] gesture special` after tapping Resume / `COPY FOR AI`).
- Slider grabbers are the theme default (small); the `-`/`+` buttons (80 px) are the precise
  thumb controls. A shared UI theme arrives with T-007c.
