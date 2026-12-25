# game/vehicles/pack

## Scope
Vehicle packs (ADR 0023): data-only cars (`manifest.json` + `model.glb` + optional `thumb.png`)
on a roster `base`, downloaded only from the owner's curated library. Never code.

## Files
- `pack_manifest.gd` (`PackManifest`, format 1, id `pack.<id>`), `pack_loader.gd` (`PackLoader`:
  scans `user://vehicle_packs/<id>/`, `packs.*` limits, glb magic check, `GLTFDocument`, registers
  physics in `Tuning.config.packs` + the car in `VehicleRegistry`), `pack_visual_fit.gd`
  (`PackVisualFit`: model -> `Visual/Model`, nose -Z, length, ground; markers mapped from base to
  pack model bounds; base MG + muzzle when missing) — T-027a. Model material `reverse_light`
  (on `body`) = the car's own reverse lights, no box lenses; `turn_signal_left` / `_right` blink
  with the steer (`prototype/lamp_rig.gd`, T-030 / T-031).
- `pack_archive.gd` (`PackArchive`: flat zip, whitelist, size caps, PNG check),
  `pack_installer.gd` (`PackInstaller`: sha256, staging, atomic replace, a failed update keeps the
  old version), `library_catalog.gd` (`LibraryCatalog`), `vehicle_library.gd` (`VehicleLibrary`
  Node: HTTP catalog / zip / thumbnails, one download at a time) — T-027b.
- `peer_pack.gd` (`PeerPack`, T-027c): the 2P opponent's pack as a transient `pack.<id>@peer` (spec
  physics + base visual, never on disk or in `pack_ids()`); an installed folder keeps its zip's
  checksum in `source.sha256`.
- `library_server.gd` (`LibraryServer`: URL + API key typed in the game, `user://vehicle_library.cfg`;
  key sent as `Authorization: Bearer` + `X-API-Key` only to the catalog's origin) — T-027d.
- `library_server_share.gd` (`LibraryServerShare`: `carwars://library?u=...&k=...` QR payload codec,
  also decodes plain http(s) URLs & JSON; `active_url()`).
- Catalog builder (owner): `tools/vehicle_packs/build_catalog.py` (renders a missing thumb.png from
  the model: `render_thumb.py`, T-027e); own server (Docker, API key,
  auto-rebuild): `tools/vehicle_packs/server/`; hosting: `docs/vehicle-library.md`.

## Public API
- `PackLoader.scan(root = PACKS_DIR) -> {folder: problems}`, `load_pack(dir) -> problems`,
  `unload(vehicle_id)`, `load_model(path)`, `triangle_count(root)`; `PackVisualFit.apply(car,
  manifest, model)`, `model_aabb(node)`; `PackManifest.parse(text)`, `from_dict`, `valid_id`.
- `PackInstaller.install_zip(zip, id, sha256, root)`, `uninstall(vehicle_id, root)`,
  `installed_version(id, root)`, `installed_sha256(dir)`, `file_sha256(path)`, `remove_tree(path)`.
- `PeerPack.spec_of(id)`, `parse(raw)`, `register(raw) -> id`, `sim_hash(id)`; `PackVisualFit.apply_base(car, manifest)`.
- `VehicleLibrary` (add to the tree): `catalog_url()` (in-game `LibraryServer.url()` > debug
  file `user://vehicle_library_url.txt` > `car_wars/vehicle_library_url`), `fetch_catalog()`, `load_catalog_text(text)`,
  `entries`, `entry(id)`, `status(e)` (`download/installed/update/unsupported`), `install(e)`,
  `install_from_file(e, zip)`, `cancel()`, `fetch_thumb(e)`, `busy_id`, `packs_root`; signals
  `catalog_loaded(error_key)` (`LIB_NO_URL/OFFLINE/UNAUTHORIZED/BAD_CATALOG`), `install_progress(id, f)`, `install_finished(id, problems)`,
  `thumb_loaded(id, tex)`.
- Registry side: `VehicleRegistry.register_pack / unregister_pack / pack_ids / is_pack /
  base_id / pack_manifest / pack_dir` (`game/vehicles/AGENTS.md`).

## Tests
- `tests/unit/test_peer_pack.gd`, `tests/sim/test_loopback_vehicle_pack.gd` (2P, T-027c), `tests/unit/test_library_server.gd`, `test_library_qr.gd`, `test_vehicle_pack.gd`, `tests/sim/test_vehicle_pack.gd`, `tests/unit/test_vehicle_library.gd`,
  `tests/unit/test_vehicle_library_ui.gd`, `tests/net_real/test_vehicle_library_http.gd`
  (fixtures: `tests/support/pack_fixture.gd`, `tiny_http_server.gd`).
- Look: `tests/capture/vehicle_pack_capture.tscn`, `tests/capture/vehicle_library_capture.tscn`
  (`CARWARS_CAPTURE_LIBRARY=1` for the library screen, `=server` for the SERVER dialog).
