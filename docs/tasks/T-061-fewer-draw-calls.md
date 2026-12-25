# T-061 — Fewer draw calls, same picture

- **Status:** done (Claude Code, 2026-12-25; waiting for owner: phone FPS check)
- **Read first (context budget):** `game/sim/props/AGENTS.md`, `game/sim/pickups/AGENTS.md`, `game/sim/vfx/AGENTS.md`, `game/sim/props/prop_visual.gd`
- **Touch ONLY:** `game/sim/props/`, `game/sim/pickups/`, `game/sim/vfx/`, `game/vehicles/prototype/`, `game/tests/` (+ shared files)

## Goal
Owner: "Czy widzisz jakieś optymalizacje wydajności jakie moglibyśmy zrobić bez pogorszenia
grafiki?" Cut the draw calls of small arena objects and car shadows without changing the look.

## Requirements
1. Boost Pad: repeated parts drawn as `MultiMesh`es.
2. Fuel barrels: all intact barrels of an arena in one batch; hit flash, blast and round reset as before.
3. Car and crate shadows: one draw per mesh and cull mode, same silhouette, damage and LOD steps.

## Done when
- `test_draw_batches.gd` green; before / after captures match; phone FPS check listed for the owner.
