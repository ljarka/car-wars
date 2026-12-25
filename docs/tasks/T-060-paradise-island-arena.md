# T-060 — *Paradise Island*: tropical island arena with a realistic sea

- **Status:** done (Claude Code, 2026-12-25; waiting for owner: phone FPS and look check)
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (§7.1, §7.2), `game/arenas/AGENTS.md`, `game/sim/props/AGENTS.md`, `game/assets/look/AGENTS.md`, `tools/assets/README.md`
- **Touch ONLY:** `game/arenas/`, `game/sim/props/ocean.gd`, `game/assets/look/`, `tools/assets/island_*`, `tools/assets/skyline_island/`, `tools/assets/surf_sfx/`, `game/tests/` (+ shared files)

## Goal
Owner: "Dodaj jeszcze jedną arenę, którą ma być bezludna, tropikalna, rajska wyspa. Z pięknymi
widokami, realistyczna woda dookoła". Built in (not a pack), so 2P works.

## Requirements
1. `arena:paradise_island` per game-design §7.1, point-symmetric, `layout.json` written by
   `tools/assets/island_kit/make_layout.py`; no buildings or people, only what the sea threw out.
2. Real ground relief: a height map (`HeightmapGround`) for collision, mesh and water depth.
3. Sea without screen or depth textures (mobile): depth colour, simulated wave normals, foam on the
   beach and the reef, caustics, sun glitter; cars wade in the lagoon (`Ocean` is a `WaterZone`).
4. The reef closes the arena; bots avoid deep water and drive every waypoint edge.
5. Views: hill with two waterfalls, stone arches, shipwreck, sea stacks, far islands, cumulus.

## Done when
- Sim tests: contract, every waypoint edge, ground vs. layout, lagoon, reef ring, Guest prediction
  through the lagoon, bot audit.
- Captures inspected; Arena Select thumbnail and README refreshed.
