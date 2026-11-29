# game/assets

## Scope
CC0 `.glb` kits, CC0 `.ogg`, `look/` (shared environment, palettes, `world_surface` shader),
particle flipbooks, `generated/` (outputs of `tools/assets/`), `LICENSE-ASSETS.md`
(ADR 0003, ADR 0016). Commit the `.import` files Godot generates.

## Files
- `LICENSE-ASSETS.md` — every asset directory with source URL, version/date, license
  (`check-boundaries.sh` fails on an unlisted directory).
- `icon.svg` — app icon (`application/config/icon`), made for this project, CC0.
- Kenney Car Kit / props kit / SFX pack: **waiting for owner** (CLI download blocked, T-002).
  Record the 4 car file names (Crusher = garbage truck, Interceptor, Bruiser, Viper) here.

## Public API
- `res://assets/icon.svg`.

## Tests
- Loaded by the runner's load check; looks verified with `capture-scene.sh`.
