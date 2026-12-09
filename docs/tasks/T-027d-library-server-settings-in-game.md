# T-027d — Vehicle Library server URL + API key set in the game

- **Status:** in progress (Claude Code, 2026-12-09)
- **Read first (context budget):** `game/vehicles/pack/AGENTS.md`, `game/ui/AGENTS.md`, [docs/vehicle-library.md](../vehicle-library.md)
- **Touch ONLY:** `game/vehicles/pack/` (server settings + request headers), `game/ui/vehicle_library_screen.*`, `game/ui/library_server_dialog.gd` (+ shared files: `strings.csv`, `game/tests/`, docs)

## Goal
The owner asked to type the catalog server URL and an API key in the game instead of baking the
URL into `project.godot` (T-027b). The library may then live on a private server.

## Requirements
1. `LibraryServer` keeps `url` + `api_key` in `user://vehicle_library.cfg` (app-private).
   URL order: in-game setting > debug override file > `car_wars/vehicle_library_url`. Only
   `http://` / `https://` URLs are accepted.
2. Every library request (catalog, pack zip, thumbnail) sends `Authorization: Bearer <key>` and
   `X-API-Key: <key>` when a key is set — **only** to the catalog's own scheme + host + port
   (never leak the key to another host an absolute url points at).
3. HTTP 401 / 403 on the catalog shows "the library rejected the API key" (EN + PL).
4. Library screen header gets a SERVER button: dialog with URL + API key (masked) fields,
   SAVE re-fetches the catalog. Works in a release build (no adb needed).

## Done when
- `./scripts/verify.sh` green; unit test (persistence, URL order, header scoping), net_real test
  (server that requires the key: 401 without, catalog with), UI test (dialog saves + refetches);
  capture of the dialog.
