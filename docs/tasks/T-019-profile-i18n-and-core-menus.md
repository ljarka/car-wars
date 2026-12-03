# T-019 — `ProfileStore`, EN+PL `strings.csv`, Title, Settings & Results UI

- **Status:** done (Antigravity, 2026-12-03)
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (§1, §2.1, §10), [docs/debug-protocol.md](../debug-protocol.md) §1, `game/ui/AGENTS.md`, `game/translations/strings.csv`
- **Touch ONLY:** `game/core/profile_store.gd`, `game/translations/strings.csv`, `game/ui/title_screen.*`, `game/ui/settings_screen.*`, `game/ui/results_screen.*`, `game/tests/unit/test_profile_and_i18n.gd`, shared files

## Goal
Local profile/stats persistence, complete English + Polish localization, and the Title, Settings,
and Match Results / Rematch screens.

## Requirements
1. `ProfileStore` (`user://profile.json`, atomic write via temp file + rename, `schema_version`
   field + migration hook): nickname, preferred car, tilt preset, tilt on/off, audio/haptics toggles,
   debug gestures & DBG toggles, quality preset (`Auto/High/Low`), language (`auto/en/pl`),
   win/loss counters. Tilt preset, tilt on/off and debug gestures write the existing local tuning
   keys (`controls.gyro_max_tilt_deg`, `controls.tilt_enabled`, `controls.debug_gestures`) — one
   source of truth, no duplicate in the profile.
2. Complete `strings.csv` (`en` + `pl`) for menus, vehicles, weapons, Specials, arenas, HUD
   warnings, `TUNE` panel chrome, `DBG` labels, and permission/disconnect/reject messages
   (`TUNE` parameter labels come from `tuning_schema.json`).
3. `ui:title` (nickname, stats, Solo / 2P Wireless, `TUNE` icon), `ui:settings`, `ui:results`
   (Rematch / Back) — `.tscn` ≤ 250, `.gd` ≤ 300 lines, inside the safe area.
4. Tests: defaults, corrupted-file recovery, schema migration, 100% EN/PL key coverage.

5. Capture Title, Settings and Results in `en` and `pl` with `capture-scene.sh`; inspect (no
   clipped Polish strings, consistent style with the HUD).

## Done when
- `./scripts/verify.sh` green (including `check-boundaries.sh` i18n verification).
