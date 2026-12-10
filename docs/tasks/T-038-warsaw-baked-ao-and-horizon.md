# T-038 — Warsaw look: baked AO in the building textures + painted horizon backdrop

- **Status:** in progress (Claude Code, 2026-12-10)
- **Read first (context budget):** `game/assets/look/AGENTS.md`, `tools/assets/warsaw_kit/generate.py`, `tools/assets/_mesh_kit.py`, `game/arenas/warsaw_bemowo/`
- **Touch ONLY:** `tools/assets/warsaw_kit/`, `tools/assets/textures/`, `game/assets/generated/warsaw_kit/`, `game/assets/generated/textures/`, `game/arenas/warsaw_bemowo/`, `game/arenas/prefabs/`, `game/assets/look/`, `game/tests/`, docs

## Goal
Owner: "Czy w Godot jesteśmy w stanie uzyskać lepszą grafikę?" → try it on Warsaw and show a
before/after comparison; also a cheap painted city on the horizon. `LightmapGI` cannot be baked
from a script and the arena is built at runtime, so ambient occlusion is baked in Blender into
the generated buildings' base colour (zero runtime cost).

## Requirements
1. Blender bakes AO (with a temporary ground plane) into one texture per building piece
   (`block_tall`, `block_modern`, `school`, `parking_podium`); every material keeps its own
   roughness / metal / emission and samples the baked colour.
2. `HorizonBackdrop`: an unshaded, shadowless ring far outside the arena with a generated Warsaw
   skyline texture (own work, CC0); 1–2 draw calls.
3. Before/after captures from the same views; FPS on the owner's phone before/after.

## Done when
- `./scripts/verify.sh` green; comparison shown to the owner; FPS not worse by more than ~5.
