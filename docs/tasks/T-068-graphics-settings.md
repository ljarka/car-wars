# T-068 — Graphics settings

- **Status:** done (Claude Code, 2026-12-27; waiting for owner: phone check)
- **Read first (context budget):** `game/core/AGENTS.md`, `game/ui/AGENTS.md`, `game/assets/look/AGENTS.md`
- **Touch ONLY:** `game/core/`, `game/ui/`, `game/assets/look/arena_look.gd`, `game/tests/` (+ shared files)

## Goal
Owner: "Ogólnie w ustawieniach mogłyby być ustawienia grafiki". One screen where the player trades
looks for frame rate, including the smooth-edges switch agreed on earlier the same day.

## Requirements
1. Preset, resolution, shadows, smooth edges, glow, effects; applied and saved on tap, EN + PL.
2. Existing profiles keep their preset and look the same.

## Done when
- `test_graphics_options.gd` green; capture of the panel; phone check listed for the owner.
