# game/arenas/pack

## Scope
Downloadable arena packs (T-056a, mirrors ADR 0023): data-only arenas (`manifest.json` +
`layout.json` + optional `missions.json`, `thumb.png`, `assets/*.glb`) under
`user://arena_packs/<id>/`. Zero `.gd` scripts.

## Files
- `arena_pack_manifest.gd` (`ArenaPackManifest`) — format 1, `pack.<id>`, name, version,
  `palette` (`warsaw|farm|desert|scrapyard|rooftop`), `missions_only`, description.
- `arena_pack_archive.gd` (`ArenaPackArchive`) — whitelisted `.zip` extraction (no scripts,
  `.pck`, or path traversal; checks PNG & glTF magic + size caps).
- `arena_pack_installer.gd` (`ArenaPackInstaller`) — SHA-256 verification, staging extract,
  atomic replace (failed update keeps the old version), `uninstall`, `installed_version`.
- `arena_pack_loader.gd` (`ArenaPackLoader`) — scans `user://arena_packs/`, validates
  `manifest.json` + `layout.json` + `pack://assets/*.glb` triangle caps, registers in `ArenaRegistry`.
- `arena_library.gd` (`ArenaLibrary`, T-056b) — HTTP client for `<server>/arenas/catalog.json`,
  downloads `.zip` + thumbnails using `LibraryServer`, installs/updates/uninstalls via `ArenaPackInstaller`.
- `pack_arena.tscn` + `pack_arena.gd` (`PackArena`) — generic arena scene that loads any
  registered pack's `layout.json`, `LookPalette`, `ArenaBuilder`, and optional `EducationTownZones`.

## Public API
- `ArenaPackManifest.parse(text)`, `from_dict(d)`, `valid_id(raw)`, `palette_path()`.
- `ArenaPackArchive.is_allowed_entry(entry)`, `extract(zip_path, dest_dir) -> PackedStringArray`.
- `ArenaPackInstaller.install_zip(zip, id, sha256, root)`, `uninstall(arena_id, root)`,
  `installed_version(raw_id, root)`.
- `ArenaPackLoader.scan(root)`, `validate_dir(dir)`, `load_pack(dir)`, `unload(arena_id)`.
- `PackArena`: `configure(arena_id)`, `layout`, `arena_root`, `zones_root`.

## Tests
- `tests/sim/test_arena_pack.gd` (manifest, archive, ZIP install/uninstall, runtime `.glb`, drive).
