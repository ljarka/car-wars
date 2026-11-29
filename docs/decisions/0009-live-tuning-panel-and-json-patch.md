# 0009 — Data-Driven `TuningConfig` & In-Game Live Tuning Panel (`COPY DIFF JSON`)

- Status: Accepted
- Date: 2026-11-29

## Context

In a 3D arcade vehicular combat game, unit tests verify correctness, but human playtesting on a
physical phone determines the "last 20%" of **game feel** (gyro curve, suspension bounce, drift
grip, *Burnout* slow-mo duration, Sky Mortar scatter, Garbage Truck ejection impulse). Recompiling
an APK for every single number tweak would make iteration painfully slow.

## Decision

1. Centralize all tunable gameplay, physics, control, camera, slow-mo, vehicle, and weapon numbers
   in `game/config/default_tuning.json`, accessed through `TuningConfig` (`game/core/tuning_config.gd`)
   with local tester overrides stored in `user://tuning_overrides.json`.
2. Generate an in-game **`TUNE` Drawer (`ui:tuning_panel`)** automatically from `tuning_schema.gd`
   sliders that update the running game live via `Tuning.tuning_changed` + Solo sandbox helpers
   (`Refill Special & Boost`, `Cycle Weapon`, `Toggle Bot AI`).
3. Provide **`COPY DIFF JSON`** (copies a minimal `car_wars_tuning_patch` JSON of modified keys to
   the clipboard for pasting to AI agents) and **`PASTE JSON`** (imports a patch from clipboard).
4. In 2P Wireless, transmit Host's active `tuning_diff` in `match_start` so Host and Guest always
   share identical parameters without clobbering Guest's local overrides ([docs/tuning-panel.md](../tuning-panel.md)).

## Consequences

- The owner tunes game feel live on the phone and sends a 10-line JSON patch to Antigravity or
  Claude Code, which merges it cleanly into `default_tuning.json`.
- Gameplay scripts stay clean and free of scattered magic numbers.

## How to verify it still holds

- Headless tests verify `default_tuning.json` matches `tuning_schema.gd` bounds, `COPY DIFF JSON`
  emits only changed keys, `PASTE JSON` rejects out-of-range/unknown keys safely, and `RESET ALL`
  restores exact defaults.
