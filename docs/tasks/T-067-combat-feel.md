# T-067 — Combat feel: hits, blasts, sound

- **Status:** done (Claude Code, 2026-12-27; waiting for owner: phone listening and look check)
- **Read first (context budget):** `game/sim/AGENTS.md`, `game/sim/vfx/AGENTS.md`, `game/ui/AGENTS.md`
- **Touch ONLY:** `game/sim/`, `game/ui/hud/`, `game/ui/battle_scene.gd`, `game/ui/settings_screen.gd`, `game/tests/` (+ shared files)

## Goal
Owner picked all five fixes from a review of hits, explosions and combat sound.

## Requirements
1. Blasts shake the camera by distance; a switch in Settings; the fireball sits on the target.
2. Own machine gun hits are easy to see and hear.
3. The KO is audible on a phone speaker.
4. Combat sounds depend on distance and direction; no clipping.
5. The HUD shows where damage came from.
6. Presentation only: same on Solo, Host and Guest, no protocol change.

## Done when
- `test_combat_feel.gd` and all other tests are green; captures show 1, 2 and 5.
