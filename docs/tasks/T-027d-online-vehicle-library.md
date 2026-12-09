# T-027d — Online vehicle library (curated catalog, download & verify)

- **Status:** queued (after T-027c); waiting for owner: where the catalog is hosted and who curates it
- **Read first (context budget):** [ADR 0023](../decisions/0023-vehicle-packs-and-chassis-types.md) items 1 and 8, `game/vehicles/AGENTS.md` (pack API), `game/ui/AGENTS.md`, [docs/release-and-obtainium.md](../release-and-obtainium.md)
- **Touch ONLY:** `game/vehicles/pack/` (installer), `game/ui/` (library screen), `tools/vehicle_packs/` (catalog build script) (+ shared files: `strings.csv`, tuning JSONs, `game/tests/`)

## Goal
Browse a curated list of vehicle packs inside the game, download one, verify it and install it
like an imported car — including its own physics values and chosen Special.

## Requirements
1. **Catalog:** static `catalog.json` (`format`, list of `id`, `name`, `version`, `base`,
   `chassis`, `size_bytes`, `sha256`, `url`, `thumb_url`, `min_game_version`), hosted by the
   owner (proposal: a GitHub repo with packs as Release assets). URL in `project.godot`
   (`car_wars/vehicle_library_url`), not hard-coded in scripts.
2. **Pack archive:** `.zip` read with `ZIPReader`; allowed entries only `manifest.json`,
   `model.glb`, `thumb.png`; anything else (scripts, `.pck`, nested folders) rejects the pack.
3. **Install:** `HTTPRequest` download with progress and cancel; size ≤ `packs.max_download_mb`;
   `sha256` must match the catalog; then the T-027a loader validation; install atomically
   (temp folder → rename). Updates replace an older `version`; `min_game_version` respected.
4. **UI (`ui:vehicle_library`)** from the Garage: list with thumbnails, base car, handling
   summary from the physics values, `DOWNLOAD` / `INSTALLED` / `UPDATE`; offline state.
5. **Tooling:** `tools/vehicle_packs/build_catalog.py` builds the zips and `catalog.json` from
   pack folders and validates them with the same limits (fails on any error).
6. **Tests:** installer unit tests with a local fixture zip (good, bad hash, forbidden entry,
   too big, too new); no network in `verify.sh`.

## Done when
- `./scripts/verify.sh` green; a pack installs from a local HTTP server on desktop and from the
  owner's hosted catalog on the emulator; it then works in solo and 2P (T-027c path).
