# T-007b — Live **`TUNE` Panel** (`COPY DIFF JSON`, `PASTE JSON`, Sandbox Bar)

- **Status:** queued (after T-007a) — **completes `v0.1.0` Obtainium Playtest Milestone!**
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
  Report **ready to tag `v0.1.0`** (owner tags).
