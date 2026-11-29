# T-018 — `ProfileStore`, EN+PL `strings.csv`, Title, Settings & Results UI

- **Status:** queued (after T-017)
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (§1, §2.1, §10), [docs/debug-protocol.md](../debug-protocol.md), `game/translations/strings.csv`
- **Touch ONLY:** `game/core/profile_store.gd`, `game/translations/strings.csv`, `game/ui/title_screen.*`, `game/ui/settings_screen.*`, `game/ui/results_screen.*`, `game/tests/test_profile_and_i18n.gd`

## Goal
Local profile/stats persistence, complete EN + PL localization, and Title, Settings, and Match
Results / Rematch screens.

## Requirements
1. `ProfileStore` (`user://profile.json`, atomic write via temp file + rename, schema version
   field): nickname, preferred car, gyro preset, tilt on/off, audio/haptics toggles, debug gestures
   & DBG toggles, quality preset (`Auto/High/Low`), language (`auto/en/pl`), win/loss counters.
2. Complete `strings.csv` (`en` + `pl`) for menus, vehicles, weapons, Specials, arenas, HUD
   warnings, `TUNE` panel, `DBG` labels, and permission/disconnect messages.
3. `ui:title`, `ui:settings`, `ui:results` (`.tscn` ≤ 250, `.gd` ≤ 300 lines).
4. Headless `test_profile_and_i18n.gd`: defaults, corrupted-file recovery, 100% EN/PL key coverage.

## Done when
- `./scripts/verify.sh --quick` green (including `check-boundaries.sh` i18n verification).
