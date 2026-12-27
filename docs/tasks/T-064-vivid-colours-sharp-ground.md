# T-064 — Vivid colours, sharp ground

- **Status:** done (Claude Code, 2026-12-27; waiting for owner: phone look and FPS check)
- **Read first (context budget):** `game/assets/look/AGENTS.md`, `game/assets/look/ground_surface.gdshader`
- **Touch ONLY:** `game/assets/look/`, `game/arenas/arena_decor.gd`, `tools/assets/textures/`, `game/tests/unit/test_look_vfx.gd` (+ shared files)

## Goal
Owner: "Czy masz jakiś pomysł jak można poprawić grafikę w tej grze bez wpływu na wydajność?"
Better picture for the same GPU work.

## Requirements
1. Less haze near the camera, stronger colours, per arena palette.
2. Pebbles, grass and cracks on the ground and roads, with no more texture reads than before.

## Done when
- `test_look_vfx.gd` green; before / after captures of the arenas; phone check listed for the owner.
