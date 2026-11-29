# T-016 — `ProfileStore`, EN+PL `strings.csv`, Title, Settings & Results UI

- **Status:** queued (after T-015)
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (Section 1), [docs/debug-protocol.md](../debug-protocol.md), `game/translations/strings.csv`
- **Touch ONLY:** `game/core/profile_store.gd`, `game/translations/strings.csv`, `game/ui/title_screen.*`, `game/ui/settings_screen.*`, `game/ui/results_screen.*`, `game/tests/test_profile_and_i18n.gd`

## Goal
Build local player profile/stats persistence, complete English + Polish CSV localization, and the
Title (including `TUNE` quick-access), Settings, and Match Results / Rematch screens.

## Requirements
1. `ProfileStore` (`user://profile.json`): atomic save/load of nickname, preferred car, gyro preset, virtual controls, audio/haptics/DBG toggles, language (`auto/en/pl`), and win/loss counters.
2. Complete `game/translations/strings.csv` (`en` + `pl`) for all menus, vehicles, weapons, Specials, arenas, HUD warnings, `TUNE` panel, and `DBG` labels.
3. `ui:title`, `ui:settings`, and `ui:results` (`≤ 250` lines `.tscn`, `≤ 300` lines `.gd`).
4. Headless `test_profile_and_i18n.gd` verifying persistence defaults and 100% EN/PL key coverage.

## Done when
- `./scripts/verify.sh --quick` green (including `check-boundaries.sh` i18n verification).
