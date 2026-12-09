# T-027b — Online vehicle library: catalog, download, verify & custom cars in the Garage

- **Status:** done (Claude Code, 2026-12-09); waiting for owner: where the catalog is hosted and who curates it (develop against a local HTTP server meanwhile)
- **Read first (context budget):** [ADR 0023](../decisions/0023-vehicle-packs-and-chassis-types.md) items 1 and 8, `game/vehicles/AGENTS.md` (pack API from T-027a), `game/ui/AGENTS.md`, [docs/release-and-obtainium.md](../release-and-obtainium.md)
- **Touch ONLY:** `game/vehicles/pack/` (catalog client + installer), `game/ui/` (library screen, garage, `lobby_car_picker.gd`), `tools/vehicle_packs/` (catalog build script) (+ shared files: `project.godot` section, `strings.csv`, tuning JSONs, `game/tests/`)

## Goal
Vehicles come only from the owner's server (no file import on the phone). Players browse a
curated list, download a pack, and drive it in Garage and solo with its own physics and Special.

## Requirements
1. **Catalog:** static `catalog.json` (`format`, list of `id`, `name`, `version`, `base`,
   `chassis`, `size_bytes`, `sha256`, `url`, `thumb_url`, pack `format` — newer = "update the
   game"; the game has no runtime version string, so `min_game_version` was dropped). URL in
   `project.godot` (`car_wars/vehicle_library_url`). Public API for T-027c:
   `VehicleLibrary.fetch_catalog()`, `install(id, sha256)` with progress / done signals.
2. **Pack archive:** `.zip` read with `ZIPReader`; allowed entries only `manifest.json`,
   `model.glb`, `thumb.png`; anything else (scripts, `.pck`, folders) rejects the pack.
3. **Install:** `HTTPRequest` with progress and cancel; size ≤ `packs.max_download_mb`;
   `sha256` must match; then the T-027a validation; atomic (temp folder → rename); updates
   replace an older `version`; offline = clear message.
4. **UI (`ui:vehicle_library`)** from the Garage: thumbnails, base car, handling summary from
   the physics values, `DOWNLOAD` / `INSTALLED` / `UPDATE`, progress bar (EN + PL).
5. **Boot:** call `PackLoader.scan()` once at startup (T-027a has no caller yet) and log each
   rejected folder's problems to `FlightLog`.
6. **Garage & pickers:** installed packs after the roster with a `NEW` / `CUSTOM` badge and
   their own stat bars, `DELETE` with confirmation; solo battle lists them; the bot keeps roster
   cars. **2P hides packs** (`GarageScreen.include_packs = false`) — moved to T-027c with the
   lobby picker. Thumbnail = the pack's `thumb.png`, else its base car's (no runtime render).
7. **Tooling:** `tools/vehicle_packs/build_catalog.py` builds the zips + `catalog.json` from
   pack source folders with the same limits (fails on any error).
8. **Tests:** installer unit tests with local fixture zips (good, bad hash, forbidden entry,
   too big, too new); UI test lists a fixture catalog; no internet in `verify.sh`.

## Done when
- Size caps: `garage_screen.gd` is at 299 lines — split the carousel / custom-car parts out first.
- `./scripts/verify.sh` green; captures of the library and Garage inspected; a pack installs
  from a local HTTP server on desktop and the emulator and drives in a solo match.
