# T-062 — Paradise Island look fixes

- **Status:** done (Claude Code, 2026-12-26; waiting for owner: phone look and FPS check)
- **Read first (context budget):** `game/assets/look/AGENTS.md`, `game/sim/props/AGENTS.md`, `game/assets/look/ocean.gdshader`
- **Touch ONLY:** `game/assets/look/`, `game/sim/props/ocean.gd`, `game/arenas/prefabs/waterfall.*`, `game/tests/` (+ shared files)

## Goal
Owner approved four look fixes for `arena:paradise_island` before the next release.

## Requirements
1. Shadows on water are soft and natural, not sharp bright-blue patches.
2. No grey band between the sea and the horizon from a high camera.
3. No visible repeating wave tile on the open sea from above.
4. Waterfall: rock with visible layers behind it, foam where the water lands.
5. No more draw calls than before (T-061).

## Done when
- Captures (`paradise_island_capture.tscn`: `lagoon`, `air`, `wide`, `falls`, `pool`) show 1-4; tests green.
