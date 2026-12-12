# T-052 — Vehicle library: each game sees only the cars it can load

- **Status:** in progress (Claude Code, 2026-12-12)
- **Read first (context budget):** `game/vehicles/pack/library_catalog.gd`, `game/vehicles/pack/library_server.gd`, `tools/vehicle_packs/build_catalog.py`
- **Touch ONLY:** `game/vehicles/pack/`, `game/tests/`, `tools/vehicle_packs/`, docs

## Goal
Owner: "Tak, dodaj minimalną wersję gry" (so that 1.8.0 phones do not get Ibiza v13, 185k
triangles, which their 60k cap rejects). The app does not know its version name at runtime
(`application/config/version` is empty; the release script only stamps the Android preset), and
1.8.0 sends nothing new, so the filter works on pack caps instead of a version string: the game
sends its caps (`X-CarWars-Pack-Caps`), the server serves each game only the packs within them; no
header = the caps every release up to 1.8.0 had (60k triangles, 8 MB model). The panel shows the
first game version that can load each car.

## Requirements
1. `build_catalog.py`: catalog entries carry `triangles`, `materials`, `glb_bytes`, `texture_px`;
   `GAME_CAPS` (version -> caps) gives each pack its minimum game version.
2. Server: `/catalog.json` filtered by the request's caps header (absent = 1.8.0 caps).
3. Game: every library request sends the caps header; entries over the local caps are
   `unsupported` (static hosts do not filter).
4. Panel: "Dostępne od gry X" per car, warning when older games will not see it.

## Done when
- Unit tests (Python + GDScript) for the filter / unsupported marking; `./scripts/verify.sh` green.
