# Third-party & generated assets

Every directory under `game/assets/` must be listed here (checked by `scripts/check-boundaries.sh`,
ADR 0003). CC0 / public-domain sources or assets made for this project; CC BY 4.0 only when the
author is credited on the in-game Credits panel (`game/ui/credits_panel.gd`, checked by
`tests/unit/test_credits_panel.gd`). Never NC / ND licenses.

| Path | Source | Version / date | License |
|---|---|---|---|
| `icon.svg` | Made for this project (hand-written circular wheel SVG) | 2026-12-01 | CC0 1.0 |
| `icons/` | Made for this project (Android adaptive launcher icon + iOS icon PNGs rasterized from `icon.svg`) | 2026-12-01 | CC0 1.0 |
| `boot_splash.png` | Made for this project (boot splash rasterized from `icon.svg` + Car Wars palette) | 2026-12-01 | CC0 1.0 |
| `kenney_car-kit/` | Kenney — Car Kit, https://kenney.nl/assets/car-kit | zip downloaded 2026-11-30 | CC0 1.0 (`License.txt` inside) |
| `kenney_racing-kit/` | Kenney — Racing Kit (barriers, cones, fences, grandstands), https://kenney.nl/assets/racing-kit | zip downloaded 2026-11-30 | CC0 1.0 (`License.txt` inside) |
| `kenney_city-kit-industrial/` | Kenney — City Kit (Industrial) 2.0 (containers, tanks, buildings), https://kenney.nl/assets/city-kit-industrial | zip downloaded 2026-11-30 | CC0 1.0 (`License.txt` inside) |
| `kenney_factory-kit/` | Kenney — Factory Kit 3.0 (boxes, pipes, machines), https://kenney.nl/assets/factory-kit | zip downloaded 2026-11-30 | CC0 1.0 (`License.txt` inside) |
| `kenney_graveyard-kit/` | Kenney — Graveyard Kit 5.0, https://kenney.nl/assets/graveyard-kit | zip downloaded 2026-11-30 | CC0 1.0 (`License.txt` inside) |
| `kenney_impact-sounds/` | Kenney — Impact Sounds, https://kenney.nl/assets/impact-sounds | zip downloaded 2026-11-30 | CC0 1.0 (`License.txt` inside) |
| `kenney_interface-sounds/` | Kenney — Interface Sounds, https://kenney.nl/assets/interface-sounds | zip downloaded 2026-11-30 | CC0 1.0 (`License.txt` inside) |
| `kenney_sci-fi-sounds/` | Kenney — Sci-fi Sounds, https://kenney.nl/assets/sci-fi-sounds | zip downloaded 2026-11-30 | CC0 1.0 (`License.txt` inside) |
| `quaternius_trees/` | Quaternius — Textured Stylized Trees (May 2020), https://quaternius.com (converted from FBX + Textures to GLB) | zip downloaded 2026-12-10 | CC0 1.0 (`License.txt` inside) |
| `kaykit_platformer/` | Kay Lousberg — KayKit Platformer Pack 1.0, https://kaylousberg.itch.io/kaykit-platformer-pack (curated `.gltf` + shared `platformer_texture.png`) | zip downloaded 2026-12-13 | CC0 1.0 (`License.txt` inside) |
| `bowling_pack/` | EverZax — *Bowling Pack (Bowling Pins & Ball)* on Sketchfab, https://sketchfab.com/3d-models/bowling-pack-bowling-pins-ball-52743c4714c14211ac71d2fe1e5c8da3 (single pin mesh extracted via `tools/assets/education_town/extract_bowling_pin.py`, painted number textures via `render_pin_textures.swift`) | downloaded 2026-12-13 | Sketchfab Standard (modified) |
| `sketchfab_cars/` | Elbolillo — *Car* on Sketchfab, https://sketchfab.com/3d-models/car-eff4277f263d44fdb4a3f4551d41b3de (5 exterior cars split & normalized) | downloaded 2026-12-10 | CC BY 4.0 (modified: split & resized textures) |
| `jagobo_elms/` | Jagobo — *High Detail Elm Tree Collection*, https://sketchfab.com/3d-models/high-detail-elm-tree-collection-0fee36ee370244688c91ab430f87b039 (2 elms extracted, bark decimated & textures resized for mobile) | downloaded 2026-12-10 | CC BY 4.0 (modified) |
| Vehicle library pack `delorean_bttf` (served from the owner's server, not in this repo) | Ddiaz Design — *1985 DeLorean DMC-12 Time Machine BTTF*, https://sketchfab.com/3d-models/1985-delorean-dmc-12-time-machine-bttf-c6d865257d344523be373f543323ae18 (decimated, materials merged, game lamp materials; converter `~/car-wars-server/tools/convert_delorean_bttf.py`) | downloaded 2026-12-12 | CC BY-NC-SA 4.0 (modified; non-commercial, the modified model stays CC BY-NC-SA 4.0) |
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
| `generated/warsaw_kit/` | `tools/assets/warsaw_kit/generate.py` (Blender 5.2.3, seeded): prefab block, modern tower, underground car park, school, basketball court + hoop, swings, slide, street lamp, bench; baked AO + weathering textures (T-038) | 2026-12-10 | CC0 1.0 |
| `generated/skyline/` | `tools/assets/skyline/generate.gd` (Godot, seeded): painted horizon panoramas for the non-Warsaw arenas (T-038) | 2026-12-11 | CC0 1.0 |
| `generated/skyline_warsaw/` | `tools/assets/skyline_warsaw/generate.py` (Blender Cycles, seeded): Warsaw horizon panorama rendered from an original stylised 3D city (T-046) | 2026-12-11 | CC0 1.0 |
| `generated/clouds/` | `tools/assets/clouds/generate.gd` (Godot, seeded): tileable painted cloud layers for the arena skies (T-040) | 2026-12-11 | CC0 1.0 |
| `generated/alpine_kit/` | `tools/assets/alpine_kit/generate.py` (Blender 5.2.3, seeded): snowy pines, rock, snow bank, snowman, track, crossing sign, chalet, station, tunnel portal, bridge, steam engine, wagons | 2026-12-24 | CC0 1.0 |
| `generated/skyline_frost/` | `tools/assets/skyline_frost/generate.py` (numpy in Blender 5.2.3, seeded): ray-cast alpine panorama | 2026-12-24 | CC0 1.0 |
| `generated/island_kit/` | `tools/assets/island_kit/generate.py` (Blender 5.2.3, seeded): palms, bush, fern, beach grass, rocks, stone arch, sea stacks, shipwreck, plank ramp, drift log | 2026-12-25 | CC0 1.0 |
| `generated/island_terrain/` | `tools/assets/island_terrain/generate.py` (numpy in Blender 5.2.3, seeded): island height map, ground mask, detail and ocean wave textures | 2026-12-25 | CC0 1.0 |
| `generated/skyline_island/` | `tools/assets/skyline_island/generate.py` (numpy in Blender 5.2.3, seeded): tropical panorama with far islands and cumulus | 2026-12-25 | CC0 1.0 |
| `generated/surf_sfx/` | `tools/assets/surf_sfx/generate.py` (numpy, synthesized): surf and waterfall loops | 2026-12-25 | CC0 1.0 |
| `generated/train_sfx/` | `tools/assets/train_sfx/generate.gd` (Godot, synthesized): crossing bell, steam whistle, exhaust beats | 2026-12-24 | CC0 1.0 |
| `generated/farm_kit/` | `tools/assets/farm_kit/generate.py` (Blender 5.2.3, seeded): barn, pond, silo, windmill, hay bale, ranch fence | 2026-11-30 | CC0 1.0 |
| `generated/foliage/` | `tools/assets/foliage/generate.py` (Blender 5.2.3, seeded): oak tree, pine tree, green bush, desert sagebrush, joshua tree, rooftop planter bush | 2026-12-03 | CC0 1.0 |
| `generated/cars/` | `tools/assets/cars/generate.py` (Blender 5.2.3, combat upgrades on CC0 Kenney Car Kit) | 2026-11-30 | CC0 1.0 |
| `generated/sfx/` | `tools/assets/sfx/generate.gd` (Godot PCM WAVs) + `tools/assets/sfx/generate_elevenlabs.py` (ElevenLabs Sound Generation API, Starter commercial license): per-car engines, weapons, Specials, impacts, suspension, splash, arena music | 2026-12-03 | CC0 1.0 / ElevenLabs Commercial |

Only the `GLB format` models (+ `Textures/colormap.png` they reference) and the `.ogg` audio are
imported; previews, FBX/OBJ/STL/DAE copies and the zips' own docs are left out.
