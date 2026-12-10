# Third-party & generated assets

Every directory under `game/assets/` must be listed here (checked by `scripts/check-boundaries.sh`,
ADR 0003). Only CC0 / public-domain sources or assets made for this project.

| Path | Source | Version / date | License |
|---|---|---|---|
| `icon.svg` | Made for this project (hand-written circular wheel SVG) | 2026-12-01 | CC0 1.0 |
| `icons/` | Made for this project (Android adaptive launcher icon PNGs rasterized from `icon.svg`) | 2026-12-01 | CC0 1.0 |
| `boot_splash.png` | Made for this project (boot splash rasterized from `icon.svg` + Car Wars palette) | 2026-12-01 | CC0 1.0 |
| `kenney_car-kit/` | Kenney — Car Kit, https://kenney.nl/assets/car-kit | zip downloaded 2026-11-30 | CC0 1.0 (`License.txt` inside) |
| `kenney_racing-kit/` | Kenney — Racing Kit (barriers, cones, fences, grandstands), https://kenney.nl/assets/racing-kit | zip downloaded 2026-11-30 | CC0 1.0 (`License.txt` inside) |
| `kenney_city-kit-industrial/` | Kenney — City Kit (Industrial) 2.0 (containers, tanks, buildings), https://kenney.nl/assets/city-kit-industrial | zip downloaded 2026-11-30 | CC0 1.0 (`License.txt` inside) |
| `kenney_factory-kit/` | Kenney — Factory Kit 3.0 (boxes, pipes, machines), https://kenney.nl/assets/factory-kit | zip downloaded 2026-11-30 | CC0 1.0 (`License.txt` inside) |
| `kenney_graveyard-kit/` | Kenney — Graveyard Kit 5.0, https://kenney.nl/assets/graveyard-kit | zip downloaded 2026-11-30 | CC0 1.0 (`License.txt` inside) |
| `kenney_impact-sounds/` | Kenney — Impact Sounds, https://kenney.nl/assets/impact-sounds | zip downloaded 2026-11-30 | CC0 1.0 (`License.txt` inside) |
| `kenney_interface-sounds/` | Kenney — Interface Sounds, https://kenney.nl/assets/interface-sounds | zip downloaded 2026-11-30 | CC0 1.0 (`License.txt` inside) |
| `kenney_sci-fi-sounds/` | Kenney — Sci-fi Sounds, https://kenney.nl/assets/sci-fi-sounds | zip downloaded 2026-11-30 | CC0 1.0 (`License.txt` inside) |
| `look/` | Made for this project (T-007c): shared environment, palettes, `world_surface.gdshader`, surface materials, blob shadow | 2026-11-30 | CC0 1.0 |
| `fonts/` | Russo One (Jovanny Lemonad) + Rubik (The Rubik Project Authors) + Righteous (Astigmatic), https://github.com/google/fonts (`ofl/russoone`, `ofl/rubik`, `ofl/righteous`) | downloaded 2026-11-30 | SIL OFL 1.1 (`OFL-*.txt` beside the fonts) |
| `generated/` | Own generated assets (ADR 0016 item 6), one folder per generator in `tools/assets/` | 2026-11-30 | CC0 1.0 |
| `generated/textures/` | `tools/assets/textures/generate.gd` (Godot, seeded noise): surface detail, flipbooks, decals, UI icons | 2026-11-30 | CC0 1.0 |
| `generated/rock_mesa/` | `tools/assets/rock_mesa/generate.py` (Blender 5.2.3, seeded) | 2026-11-30 | CC0 1.0 |
| `generated/ramp/` | `tools/assets/ramp/generate.py` (Blender 5.2.3) | 2026-11-30 | CC0 1.0 |
| `generated/wall/` | `tools/assets/wall/generate.py` (Blender 5.2.3, seeded) | 2026-11-30 | CC0 1.0 |
| `generated/roster/` | `tools/assets/roster/generate.py` (Blender 5.2.3): original 1970s-inspired cars modelled from scratch | 2026-11-30 | CC0 1.0 |
| `generated/weapons/` | `tools/assets/weapons/generate.py` (Blender 5.2.3): Standard Weapon pods (Auto-Cannon, Machine Gun, Mine Dropper, Sky Mortar, Homing Missile, Rocket Salvo) modelled from scratch | 2026-12-01 | CC0 1.0 |
| `generated/crates/` | `tools/assets/crates/generate.py` (Blender 5.2.3): planked pickup crates with stencilled markings, modelled from scratch | 2026-12-01 | CC0 1.0 |
| `generated/arena_kit/` | `tools/assets/arena_kit/generate.py` (Blender 5.2.3, seeded): rock formations, fence, tank, wooden ramp, cacti, poles, billboard, gas station | 2026-11-30 | CC0 1.0 |
| `generated/warsaw_kit/` | `tools/assets/warsaw_kit/generate.py` (Blender 5.2.3, seeded): prefab block, modern tower, underground car park, school, basketball court + hoop, swings, slide, street lamp, bench | 2026-12-10 | CC0 1.0 |
| `generated/farm_kit/` | `tools/assets/farm_kit/generate.py` (Blender 5.2.3, seeded): barn, pond, silo, windmill, hay bale, ranch fence | 2026-11-30 | CC0 1.0 |
| `generated/foliage/` | `tools/assets/foliage/generate.py` (Blender 5.2.3, seeded): oak tree, pine tree, green bush, desert sagebrush, joshua tree, rooftop planter bush | 2026-12-03 | CC0 1.0 |
| `generated/cars/` | `tools/assets/cars/generate.py` (Blender 5.2.3, combat upgrades on CC0 Kenney Car Kit) | 2026-11-30 | CC0 1.0 |
| `generated/sfx/` | `tools/assets/sfx/generate.gd` (Godot PCM WAVs) + `tools/assets/sfx/generate_elevenlabs.py` (ElevenLabs Sound Generation API, Starter commercial license): per-car engines, weapons, Specials, impacts, suspension, splash, arena music | 2026-12-03 | CC0 1.0 / ElevenLabs Commercial |

Only the `GLB format` models (+ `Textures/colormap.png` they reference) and the `.ogg` audio are
imported; previews, FBX/OBJ/STL/DAE copies and the zips' own docs are left out.
