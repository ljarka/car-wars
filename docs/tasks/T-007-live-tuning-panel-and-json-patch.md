# T-007 — Live **`TUNE` Panel** (`COPY DIFF JSON`, `PASTE JSON` & Sandbox Bar)

- **Status:** queued (after T-006) — **completes `v0.1.0` Obtainium Playtest Milestone!**
- **Read first (context budget):** [docs/tuning-panel.md](../tuning-panel.md), [ADR 0009](../decisions/0009-live-tuning-panel-and-json-patch.md), `game/config/tuning_schema.gd`, `game/core/tuning_config.gd`
- **Touch ONLY:** `game/ui/tuning_panel.gd`, `game/ui/tuning_panel.tscn`, `game/tests/test_tuning_panel.gd`

## Goal
Build the schema-driven in-game **`TUNE` Drawer (`ui:tuning_panel`)** so the owner can adjust every
feel parameter live on the phone, test immediately in the arena, and tap **`COPY DIFF JSON`** to
send exact overrides back to AI agents.

## Requirements
1. `tuning_panel.tscn` + `.gd` (accessible from Pause Menu, Title, and `DBG` bar / `F4`):
   - Category tabs (`Controls`, `Driving`, `Camera & Slow-Mo`, `Vehicles`, `Weapons`) auto-generated from `tuning_schema.gd`.
   - Touch-friendly Slider + `-` / `+` step buttons + value readout + amber `*` modified badge + per-row `↺` reset.
   - **`COPY DIFF JSON`** (copies `car_wars_tuning_patch` of modified keys to clipboard), **`PASTE JSON`** (validates & applies clipboard JSON), **`RESET TAB`**, and **`RESET ALL`**.
   - Solo Sandbox bar (hidden in 2P): `Refill Special & Boost`, `Cycle Weapon`, `Toggle Bot Idle/Active`.
2. Headless `test_tuning_panel.gd`: instantiate `tuning_panel.tscn`, verify slider count matches schema, simulate value edit → assert `COPY DIFF JSON` contains the exact modified key and `RESET ALL` clears it.

## Done when
- `./scripts/verify.sh` green; ready to tag **`v0.1.0`** for first **Obtainium** phone playtest!
