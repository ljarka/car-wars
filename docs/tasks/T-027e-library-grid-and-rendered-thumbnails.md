# T-027e — Vehicle Library as a card grid + thumbnails rendered from the real model

- **Status:** in progress (Claude Code, 2026-12-09)
- **Read first (context budget):** `game/vehicles/pack/AGENTS.md`, `game/ui/AGENTS.md`, [docs/vehicle-library.md](../vehicle-library.md)
- **Touch ONLY:** `game/ui/vehicle_library_screen.*`, `tools/vehicle_packs/` (catalog build, thumbnail renderer, server image) (+ shared files: `strings.csv`, `game/tests/`, docs)

## Goal
Owner request: the library shows cars as square cards in a grid (not a list), and every picture
comes from the server and shows the pack's real model (not the base car).

## Requirements
1. `tools/vehicle_packs/render_thumb.py`: renders `model.glb` (binary glTF, embedded PNG/JPEG
   textures, node transforms, base colour factors) to a transparent 3/4-view PNG with flat
   lighting and a soft ground shadow. Pillow only, no GPU (runs in the server's Docker image).
2. `build_catalog.py`: a pack without `thumb.png` gets the rendered one, both in `thumbs/<id>.png`
   and inside the zip (so the Garage card shows it after install). An author's `thumb.png` wins.
3. Library screen: responsive grid of cards (picture on top, name, base, stats, action button
   + progress); a neutral placeholder until the server picture arrives (never the base car).

## Done when
- `./scripts/verify.sh` green; UI test for the grid; capture of the grid; the Docker server serves
  a rendered thumbnail for a pack without `thumb.png`.
