# T-007 — Live **`TUNE` Panel** (`COPY DIFF JSON`, `PASTE JSON`, Sandbox Bar) + Sandbox Arena

- **Status:** queued (after T-006) — **completes `v0.1.0` Obtainium Playtest Milestone!**
- **Read first (context budget):** [docs/tuning-panel.md](../tuning-panel.md), [ADR 0009](../decisions/0009-live-tuning-panel-and-json-patch.md), `game/config/tuning_schema.gd`, `game/core/tuning_config.gd`
- **Touch ONLY:** `game/ui/tuning_panel.gd`, `game/ui/tuning_panel.tscn`, `game/arenas/sandbox/`, `game/tests/test_tuning_panel.gd`

## Goal
The schema-driven in-game **`TUNE` drawer (`ui:tuning_panel`)** plus a minimal **sandbox arena**
(flat ground, walls, 2 ramps, a few static target blocks) set as the main scene, so `v0.1.0` is
drivable and tunable on the phone.

## Requirements
1. `tuning_panel.tscn` + `.gd` (from Pause, Title, `DBG` bar / `F4`):
   - Tabs auto-generated from `tuning_schema.gd` (`Controls`, `Driving`, `Camera & Slow-Mo`,
     `Vehicles`, `Weapons`, `Haptics`).
   - Slider + `-` / `+` buttons + value readout + amber `*` modified badge + per-row `↺` reset.
   - `COPY DIFF JSON`, `PASTE JSON` (validated), `RESET TAB`, `RESET ALL`.
   - Solo Sandbox bar (hidden in 2P): `Refill Special & Boost`, `Cycle Weapon`, `Toggle Bot Idle/Active`
     (buttons without a target yet are disabled, not hidden).
2. `game/arenas/sandbox/` (`≤ 250` lines `.tscn`): drivable playground with one player car,
   chase cam, and the `DBG` overlay.
3. Headless `test_tuning_panel.gd`: slider count matches schema; edit → `COPY DIFF JSON` contains
   exactly the modified key; `RESET ALL` clears it.

## Done when
- `./scripts/verify.sh` green; tag **`v0.1.0`** for the first Obtainium phone playtest.
