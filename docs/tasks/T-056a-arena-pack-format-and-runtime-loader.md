# T-056a — Arena pack format, runtime loader & dynamic `ArenaRegistry`

- **Status:** in progress (Antigravity, 2026-12-13)
- **Read first (context budget):** `game/arenas/AGENTS.md`, `game/arenas/arena_registry.gd`,
  `game/arenas/layout_schema.gd`, `game/arenas/scenery_batcher.gd`, `game/vehicles/pack/AGENTS.md`
- **Touch ONLY:** new `game/arenas/pack/`, `game/arenas/` (`arena_registry.gd`, `layout_schema.gd`,
  `arena_builder.gd`, `scenery_batcher.gd`), `game/ui/scene_router.gd` (boot scan), `game/tests/`, docs

## Goal
Data-only downloadable arenas (mirroring vehicle packs, ADR 0023): a folder under
`user://arena_packs/<id>/` with `manifest.json`, `layout.json`, optional `missions.json`,
optional `thumb.png`, and optional `assets/*.glb` (zero `.gd` scripts). Dynamic `ArenaRegistry`
registers loaded packs so solo battle, Sandbox, and Mission Mode can instantiate them via a
single generic `pack_arena.tscn` scene.

## Requirements
1. `ArenaPackManifest` (`format: 1`, id `pack.<id>`, `name`, `version`, `palette`, `missions_only`).
   Supported palettes map to `res://assets/look/*_palette.tres` (`warsaw`, `farm`, `desert`,
   `scrapyard`, `rooftop`). Reject invalid ids, unknown palettes, or missing fields.
2. `ArenaPackArchive` + `ArenaPackInstaller`: flat/whitelisted `.zip` extraction (`manifest.json`,
   `layout.json`, optional `missions.json`, `thumb.png`, `assets/<name>.glb` — no scripts, `.pck`,
   or path traversal), SHA-256 verification, atomic staging install & uninstall.
3. `ArenaPackLoader`: validates `manifest.json` + `layout.json` (`LayoutSchema.validate`), checks
   `.glb` magic/size/triangle limits, registers the pack in `ArenaRegistry`, scans `user://arena_packs/`
   at boot (`SceneRouter`).
4. Dynamic `ArenaRegistry`: `register_pack`, `unregister_pack`, `pack_ids`, `is_pack`,
   `pack_manifest`, `pack_dir`, `instantiate(id)` (returns `pack_arena.tscn` configured for packs,
   or loads the built-in scene). `ids()` includes non-`missions_only` packs; `battle_ids()` /
   `ids(include_packs := true)` allows 2P to hide packs until 2P arena sync lands.
5. `PackArena` (`pack_arena.tscn` + `.gd`): loads the pack's `layout.json`, applies its `LookPalette`,
   runs `ArenaBuilder.build` (with `pack://assets/<name>.glb` scenery resolved via `GLTFDocument`
   and batched by `SceneryBatcher`), and builds `EducationTownZones` if `layout.zones` is present.
6. Unit + sim tests (`test_arena_pack.gd`): manifest/archive validation, ZIP install/uninstall,
   runtime `.glb` scenery loading, driving on a loaded pack arena.

## Done when
- Full `./scripts/verify.sh` green; pack arena loads from a `.zip` fixture, renders, and drives cleanly.
