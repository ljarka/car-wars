# tools/assets — asset generators (ADR 0016 item 6)

Scripts are the source, outputs are committed. Each `tools/assets/<name>/` holds one
deterministic generator (fixed seeds) writing into `game/assets/generated/<name>/`.
Run locally (macOS) with `./scripts/build-assets.sh [name...]`; CI and `verify.sh` never run them.

## Pinned tools
- Blender: `5.2.3` (LTS, `/Applications/Blender.app`, override with `CARWARS_BLENDER`)
- Godot: `.godot-version` (texture generators run headless with `-s`)

## Generators
| Name | Tool | Output |
|---|---|---|
| `textures` | Godot `generate.gd` | `surface_noise.png`, `ground_detail.png` (R soil, G grass, B concrete), `smoke_flipbook.png`, `fire_flipbook.png` (4x4), `flash.png`, `scorch.png`, `skid.png`, `blob_shadow.png` |
| `rock_mesa` | Blender `generate.py` | `rock_mesa.glb` (~8 m wide, 4 m tall) |
| `ramp` | Blender `generate.py` | `ramp.glb` (matches `arenas/prefabs/ramp.tscn`) |
| `wall` | Blender `generate.py` | `wall.glb` (matches `arenas/prefabs/wall.tscn`) |
| `cars` | Blender `generate.py` | `prototype.glb`, `crusher.glb`, `interceptor.glb`, `bruiser.glb`, `viper.glb` (combat upgrades on Kenney Car Kit, ≤ 4500 tris each) |

| `roster` | Blender `generate.py` | original 1970s-inspired cars from scratch: `prototype` (muscle fastback), `interceptor` (black/gold, blower, wing), `bruiser` (lifted 4x4 pickup, light bar, bass cannon), `crusher` (cab-over garbage truck, front compactor jaws), `viper` (tube-cage buggy, missile pod). Each: `body` with `paint`/`chrome`/`glass`/`taillight`… materials + 4 `wheel-*` nodes, ≤ 16000 tris |
| `weapons` | Blender `generate.py` | Standard Weapon pods bolted onto the car: `autocannon` (rotary gatling, `spin` node, left fender), `machine_gun` (pintle MG + shield, right fender), `mine_dropper` (open magazine, 3 mines, rear chute, trunk), `sky_mortar` (upright tube on trunnion turntable + shells, trunk), `homing_missile` (2 finned missiles on a rail, roof), `rocket_salvo` (2x3 tube pod, hood), `landmine` (classic olive mine with a red fuze dot, drawn by `ProjectileView` for dropped mines). Base plate at z = 0 on the mount marker, a hidden foot below it, weapon faces +Y, per-pod scale in `PODS`; ≤ 6000 tris |
| `crates` | Blender `generate.py` | pickup crates (1 m, centred): `weapon_crate` (wood, white `?` + `WEAPONS`), `repair_crate` (army green, white cross + `REPAIR`), `special_crate` (army green, gold star + `SPECIAL`, gold corners); planks, frame, braces, stencil text from Blender text objects; ≤ 8000 tris |
| `arena_kit` | Blender `generate.py` | rock formations `mesa_wide`, `mesa_tall`, `butte`, `spire`, `ridge` (material `rock` → strata shader); `fence` (wall prefab), `tank` (pillar), `ramp_wood` (ramp); scenery `saguaro_a..c`, `pole_line`, `billboard`; destructible gas station pieces (T-048, `_station.py`): `gas_station`, `gas_station_glass`, `gas_station_canopy`, `gas_station_sign`, `gas_station_ruin` |

| `warsaw_kit` | Blender `generate.py` + `make_layout.py` (Python 3) | Warsaw Bemowo (T-033): `block_tall` (prefab panel block), `block_modern` (white-frame tower), `parking_podium` (underground car park, ramp trenches, plaza), `school` (roof court, ramp rails), `basketball_court` / `_hoop`, `swing_set`, `slide`, `lamp_post`, `bench`; `make_layout.py` writes `arenas/warsaw_bemowo/layout.json` (colliders from the same `_dims.py`) |
| `skyline_warsaw` | Blender `generate.py` | `warsaw_skyline.png` (T-046): 8192 x 512 equirectangular band (-1..21.5 deg) of a stylised 3D city rendered in Cycles: stepped palace tower, mast tower, twisted ribbon tower, glass offices, panel blocks, tree belt, distance haze. `CARWARS_SKY_PREVIEW=1` (fast), `CARWARS_SKY_MARKERS=1` (u checks) |
| `farm_kit` | Blender `generate.py` | Prairie Farm (ADR 0017): `barn` (drive-through, collision in `arenas/prefabs/barn.tscn`), `pond` (UV.x = radial distance for `look/water_surface.gdshader`), `silo`, `windmill`, `hay_bale`, `ranch_fence` |
| `alpine_kit` | Blender `generate.py` + `make_layout.py` (Python 3) | Frost Pass (T-057): `snow_pine_a/b` (vertex colours, ≤ 900 tris), `snow_rock`, `snow_bank` (20 m, tiles), `snowman`, `rail_track` (20 m), `crossing_signal`, `chalet`, `station`, `tunnel_portal`, `bridge`; `make_layout.py` writes `arenas/frost_pass/layout.json` |
| `skyline_frost` | Blender `generate.py` (numpy) | `frost_skyline.png` (T-057): 4096 x 512 panorama ray-cast from a ridged-noise mountain terrain, lit from the arena sun |
| `island_kit` | Blender `generate.py` + `make_layout.py` (Python 3 + numpy) | Paradise Island (T-060): `palm_a/b/c`, `jungle_bush`, `fern`, `beach_grass` (vertex colours, UV.x = wind weight), `shore_rock`, `rock_arch`, `sea_stack_a/b`, `wreck_bow/stern`, `plank_ramp`, `drift_log`; `make_layout.py` writes `arenas/paradise_island/layout.json` (run it before `island_terrain`) |
| `island_terrain` | Blender `generate.py` (numpy), shape in `_shape.py` | `island_height.exr` (193 x 193, metres), `island_mask.png` (grass / trails / occlusion), `island_detail.png`, `ocean_waves.png` (wind sea from an inverse FFT) |
| `skyline_island` | Blender `generate.py` (numpy) | `island_skyline.png` (T-060): far volcanic islands and cumulus, lit from the arena sun |
| `surf_sfx` | Blender `generate.py` (numpy) | `surf_loop.wav`, `waterfall_loop.wav` (T-060) |

`_blender_common.py` holds shared helpers (flat shading, outward normals, budget check, GLB export).

## Rules
- **Stylized modern** (ADR 0016 item 7, look round 2): bevelled, smooth-shaded with crisp
  feature lines (`_mesh_kit.shade_sharp`), PBR-lite materials from `_mesh_kit.MATERIAL_SPECS`.
  Budgets (generator fails above): car ≤ 16000, prop ≤ 8000, set piece / formation ≤ 14000.
  Rock formations use material `rock`, mapped on import to `assets/look/surface_rock.tres`.
  Older generators (`rock_mesa`, `ramp`, `wall`, `cars`) are round-1 and no longer in the sandbox.
- `_mesh_kit.py` (loft, lathe, bevelled boxes, booleans, materials) and `_preview.py` (Eevee
  previews: `CARWARS_PREVIEW=<dir>`; `CARWARS_ONLY=a,b` limits a run) are shared.
- Collision stays primitive shapes in the prefab `.tscn` (never inline hulls).
- Outputs are CC0 (own work), listed in `game/assets/LICENSE-ASSETS.md`.
- Inspect every output with `./scripts/capture-scene.sh` before committing.
