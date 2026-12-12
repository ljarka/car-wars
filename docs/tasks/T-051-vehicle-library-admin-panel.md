# T-051 — Vehicle library: admin panel in the browser

- **Status:** done (Claude Code, 2026-12-12)
- **Read first (context budget):** `tools/vehicle_packs/server/server.py`, `tools/vehicle_packs/build_catalog.py`, `docs/vehicle-library.md`
- **Touch ONLY:** `tools/vehicle_packs/`, `docs/`

## Goal
Owner: "Potrzebuję jakiegoś sposobu zarządzania tym katalogiem pojazdów" — chose a browser panel
on the pack server: list with pictures, "po kliknięciu szczegóły i widok jak w garażu z obrotem",
publish / unpublish / delete, upload a new car. Today the catalog is only folders
(`data/packs-src/` = live, `data/staging/` = waiting).

## Requirements
1. `/admin` on the pack server, a login form on the page (like compose-cast, no browser dialog)
   + session cookie, password = a separate `CARWARS_ADMIN_KEY` (unset = the panel is off, 404); actions are POSTs that need a custom header (no cross-site form posts).
2. List of live and waiting cars: picture, name, id, version, triangles, size, problems
   (`build_catalog.check_pack`).
3. Details: a 3D model the owner can rotate and zoom (auto-turning like the Garage), manifest data.
4. Publish (waiting -> live, refused while `check_pack` reports problems), unpublish (live ->
   waiting), delete (moved to `data/trash/`, never erased), upload a `model.glb` into waiting
   (new car: name + base + special, physics = the base car's; existing id: keeps its manifest,
   version + 1). The catalog rebuilds right after each change.

## Done when
- Python unit tests for the store pass; the panel runs in the owner's Docker server and a capture
  of the list and the 3D detail view is checked.
