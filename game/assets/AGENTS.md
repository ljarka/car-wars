# game/assets

## Scope
CC0 `.glb` kits, CC0 `.ogg`, `look/` (shared environment, palettes, `world_surface` shader),
particle flipbooks, `generated/` (outputs of `tools/assets/`), `LICENSE-ASSETS.md`
(ADR 0003, ADR 0016). Commit the `.import` files Godot generates.

## Files
- `LICENSE-ASSETS.md` — every asset directory with source URL, version/date, license
  (`check-boundaries.sh` fails on an unlisted directory).
- `icon.svg` — app icon (`application/config/icon`), made for this project, CC0.
- `generated/roster/` — the 5 roster cars (look round 2, `tools/assets/roster/`): `body` +
  `wheel-*`, materials `paint` (P1/P2 colour) and `taillight` (brake lights) are driven by code.
- `generated/arena_kit/` — desert arena pieces (`tools/assets/arena_kit/`): formations (material
  `rock` → `look/surface_rock.tres`), `fence`/`tank`/`ramp_wood`/`crate_pad`/`weapon_crate` for the
  prefabs, scenery (`saguaro_*`, `pole_line`, `billboard`, `gas_station`).
- `generated/farm_kit/` — Prairie Farm pieces (ADR 0017, `tools/assets/farm_kit/`): `barn`,
  `pond` (material `water` → `look/water_surface.tres`), `silo`, `windmill`, `hay_bale`, `ranch_fence`.
- `generated/island_kit/`, `island_terrain/`, `skyline_island/`, `surf_sfx/` — Paradise Island (T-060): models, height map + sea textures, panorama, sounds.
- `generated/foliage/` — low-poly stylized arena vegetation (`tools/assets/foliage/`): `oak_tree`,
  `pine_tree`, `bush_green`, `desert_bush`, `joshua_tree`, `planter_bush`.
- `generated/cars/` — round-1 Blender combat-upgraded GLBs (no longer used by the game) (`prototype`, `crusher`, `interceptor`,
  `bruiser`, `viper`) built from `kenney_car-kit/` via `tools/assets/cars/generate.py`.
- `kenney_car-kit/` — base CC0 cars, wheels, `cone.glb`, `box.glb`, `debris-*.glb`. Nodes `body` +
  `wheel-{front,back}-{left,right}`; front faces **+Z** (Godot forward is -Z), ~0.6 m wide.
- `kenney_racing-kit/` (barriers, cones, ramps), `kenney_city-kit-industrial/` (containers,
  tanks), `kenney_factory-kit/` (boxes, pipes), `kenney_graveyard-kit/` — arena props.
  **Kit scales differ** (racing/industrial are miniature): set the scale per kit in the scene.
- `kenney_impact-sounds/`, `kenney_sci-fi-sounds/` (lasers, explosions, engines),
  `kenney_interface-sounds/` — `.ogg` SFX.
- Textures that Godot extracts from a new `.glb`: set `compress/mode=2` in their `.import`, re-import (T-066).
- Each kit keeps its `License.txt`; GLBs reference `Textures/colormap.png` — keep it beside them.

## Public API
- `res://assets/icon.svg`, `res://assets/kenney_<kit>/<model>.glb|.ogg`.

## Tests
- `test_texture_compression.gd`: model textures are VRAM-compressed.
- Loaded by the runner's load check; looks verified with `capture-scene.sh`
  (`res://tests/capture/kenney_preview.tscn` shows the 4 cars + props).
