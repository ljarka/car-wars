# T-056b — Online Arena Library: server catalog, admin tab & in-game browser

- **Status:** queued (after T-056a)
- **Read first (context budget):** `game/arenas/pack/AGENTS.md`, `game/vehicles/pack/AGENTS.md`,
  `docs/vehicle-library.md`, `game/ui/AGENTS.md`, `tools/vehicle_packs/build_catalog.py`
- **Touch ONLY:** `game/arenas/pack/` (`arena_library.gd`), `game/ui/` (`arena_library_screen.*`,
  `arena_select_screen.gd`), `tools/vehicle_packs/` (arena catalog builder + server `/arenas/` +
  `/admin` Arenas tab), `game/tests/`, docs

## Goal
Let players browse, download, update, and delete arena packs from the owner's server directly from
Arena Select (reusing the same `LibraryServer` URL + API key as the Vehicle Library).

## Requirements
1. Server & catalog builder: `tools/vehicle_packs/build_arena_catalog.py` validates
   `arenas-src/<id>/` (`manifest.json`, `layout.json`, optional `missions.json`, `assets/*.glb`,
   `thumb.png`) and writes `/arenas/catalog.json`, `/arenas/packs/<id>-v<ver>.zip`,
   `/arenas/thumbs/<id>.png`. Docker server (`server.py`) serves `/arenas/*` with the same
   `CARWARS_API_KEY` and shows an Arenas section in `/admin`.
2. `ArenaLibrary` Node (`game/arenas/pack/arena_library.gd`): fetches `<server>/arenas/catalog.json`
   using `LibraryServer` URL + API key, downloads `.zip` + thumbnails, installs via
   `ArenaPackInstaller` + `ArenaPackLoader`, supports update & uninstall.
3. In-game UI: `ARENA LIBRARY` button on `ArenaSelectScreen` (hidden in 2P) opens a card grid
   mirroring `VehicleLibraryScreen` (download / installed / update / delete + SERVER shortcut).
4. `MissionCatalog` also reads `missions.json` from installed arena packs when present.
5. Tests: unit tests for catalog/status/UI, HTTP integration test against `TinyHttpServer`,
   and capture of the Arena Library screen.

## Done when
- Full `./scripts/verify.sh` green; arena pack downloads from a local HTTP server, installs,
  appears in Arena Select, and loads cleanly.
