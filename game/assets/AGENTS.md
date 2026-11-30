# game/assets

## Scope
CC0 `.glb` kits, CC0 `.ogg`, `look/` (shared environment, palettes, `world_surface` shader),
particle flipbooks, `generated/` (outputs of `tools/assets/`), `LICENSE-ASSETS.md`
(ADR 0003, ADR 0016). Commit the `.import` files Godot generates.

## Files
- `LICENSE-ASSETS.md` — every asset directory with source URL, version/date, license
  (`check-boundaries.sh` fails on an unlisted directory).
- `icon.svg` — app icon (`application/config/icon`), made for this project, CC0.
- `kenney_car-kit/` — cars, wheels, `cone.glb`, `box.glb`, `debris-*.glb`. Vehicle models:
  Crusher = `garbage-truck.glb`, Interceptor = `sedan-sports.glb`, Bruiser = `truck.glb`,
  Viper = `race-future.glb`. Nodes `body` + `wheel-{front,back}-{left,right}` (+ `arm`/`trash`
  on the truck, `spoiler` on the sedan); front faces **+Z** (Godot forward is -Z), ~0.6 m wide.
- `kenney_racing-kit/` (barriers, cones, ramps), `kenney_city-kit-industrial/` (containers,
  tanks), `kenney_factory-kit/` (boxes, pipes), `kenney_graveyard-kit/` — arena props.
  **Kit scales differ** (racing/industrial are miniature): set the scale per kit in the scene.
- `kenney_impact-sounds/`, `kenney_sci-fi-sounds/` (lasers, explosions, engines),
  `kenney_interface-sounds/` — `.ogg` SFX.
- Each kit keeps its `License.txt`; GLBs reference `Textures/colormap.png` — keep it beside them.

## Public API
- `res://assets/icon.svg`, `res://assets/kenney_<kit>/<model>.glb|.ogg`.

## Tests
- Loaded by the runner's load check; looks verified with `capture-scene.sh`
  (`res://tests/capture/kenney_preview.tscn` shows the 4 cars + props).
