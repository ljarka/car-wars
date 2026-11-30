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
| `textures` | Godot `generate.gd` | `surface_noise.png`, `smoke_flipbook.png`, `fire_flipbook.png` (4x4), `flash.png`, `scorch.png`, `skid.png`, `blob_shadow.png` |
| `rock_mesa` | Blender `generate.py` | `rock_mesa.glb` (~8 m wide, 4 m tall) |
| `ramp` | Blender `generate.py` | `ramp.glb` (matches `arenas/prefabs/ramp.tscn`) |
| `wall` | Blender `generate.py` | `wall.glb` (matches `arenas/prefabs/wall.tscn`) |
| `cars` | Blender `generate.py` | `prototype.glb`, `crusher.glb`, `interceptor.glb`, `bruiser.glb`, `viper.glb` (combat upgrades on Kenney Car Kit, ≤ 4500 tris each) |

`_blender_common.py` holds shared helpers (flat shading, outward normals, budget check, GLB export).

## Rules
- Low-poly, flat-shaded; **triangle budget: ≤ 2000 per prop, ≤ 6000 per set piece** (the
  generator fails above its budget). Materials are placeholders — the game applies
  `assets/look/` surface materials.
- Collision stays primitive shapes in the prefab `.tscn` (never inline hulls).
- Outputs are CC0 (own work), listed in `game/assets/LICENSE-ASSETS.md`.
- Inspect every output with `./scripts/capture-scene.sh` before committing.
