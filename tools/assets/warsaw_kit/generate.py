"""Warsaw kit for the Warsaw Bemowo arena (T-033): a daytime 1970s housing estate. One GLB per
piece in `game/assets/generated/warsaw_kit/`: `block_tall` (prefab panel block), `block_modern`
(white-frame tower), `parking_podium` (underground car park, ramp trenches, plaza), `garage_door` (roll-up
`shutter` node lifted by the game when a car comes near),
`school` (brick + white, roof court, ramp rails),
`basketball_court`, `basketball_hoop`, `swing_set`, `slide`, `lamp_post`, `bench`.
T-038: `BAKE_AO` pieces get Cycles-baked AO + weathering in their base colour (`_bake.py`);
`CARWARS_NO_BAKE=1` skips it for quick geometry iterations.
Collision is primitive boxes / cylinders in `layout.json` (written by `make_layout.py` from the
same `_dims.py`) or `ArenaDecor.SCENERY_COLLIDERS`. Original designs, CC0.

Run via: ./scripts/build-assets.sh warsaw_kit   (CARWARS_PREVIEW=<dir>, CARWARS_ONLY=a,b)
"""
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bpy

import _mesh_kit as mk
from _blender_common import out_dir, reset_scene
from _buildings import block_modern, block_tall, garage_door, parking_podium
from _school import school
from _ao_bake import bake_ao_into_base_color
from _props import basketball_court, basketball_hoop, bench, lamp_post, slide, swing_set

# Estate colours (added to the shared material set for this kit only).
mk.MATERIAL_SPECS.update({
    "panel_cream": ((0.86, 0.75, 0.56), 0.0, 0.8, None, 0.0, 0.0),
    "panel_joint": ((0.55, 0.52, 0.47), 0.0, 0.85, None, 0.0, 0.0),
    "balcony_blue": ((0.22, 0.42, 0.72), 0.1, 0.5, None, 0.0, 0.0),
    "window_dark": ((0.06, 0.08, 0.10), 0.4, 0.12, None, 0.0, 0.0),
    "facade_white": ((0.92, 0.92, 0.90), 0.0, 0.6, None, 0.0, 0.0),
    "recess_dark": ((0.30, 0.27, 0.25), 0.0, 0.8, None, 0.0, 0.0),
    "glass_rail": ((0.55, 0.66, 0.72), 0.3, 0.08, None, 0.0, 0.0),
    "podium_dark": ((0.10, 0.10, 0.11), 0.1, 0.35, None, 0.0, 0.0),
    "sign_blue": ((0.05, 0.25, 0.65), 0.0, 0.4, None, 0.0, 0.0),
    "lawn": ((0.26, 0.42, 0.16), 0.0, 0.9, None, 0.0, 0.0),
    "court_red": ((0.55, 0.24, 0.17), 0.0, 0.85, None, 0.0, 0.0),
    "brick_red": ((0.46, 0.17, 0.12), 0.0, 0.85, None, 0.0, 0.0),
    "paving": ((0.62, 0.61, 0.58), 0.0, 0.85, None, 0.0, 0.0),
    "shutter_grey": ((0.52, 0.54, 0.56), 0.6, 0.45, None, 0.0, 0.0),
    # Car park interior: no sun reaches it, so a faint warm glow stands in for the ceiling lamps.
    "garage_floor": ((0.30, 0.29, 0.27), 0.0, 0.7, (0.55, 0.50, 0.42), 0.35, 0.0),
    "garage_concrete": ((0.58, 0.56, 0.52), 0.0, 0.85, (0.62, 0.57, 0.48), 0.3, 0.0),
    "garage_wall": ((0.20, 0.19, 0.18), 0.0, 0.8, (0.40, 0.36, 0.30), 0.25, 0.0),
    # Parked European cars (realistic muted metallic paint + dark trim + glass lenses)
    "car_navy": ((0.11, 0.18, 0.32), 0.55, 0.26, None, 0.0, 0.0),
    "car_silver": ((0.56, 0.60, 0.64), 0.65, 0.28, None, 0.0, 0.0),
    "car_green": ((0.10, 0.25, 0.17), 0.50, 0.28, None, 0.0, 0.0),
    "car_white": ((0.84, 0.85, 0.86), 0.20, 0.32, None, 0.0, 0.0),
    "car_trim": ((0.09, 0.09, 0.10), 0.10, 0.72, None, 0.0, 0.0),
    "car_tire": ((0.06, 0.06, 0.07), 0.0, 0.88, None, 0.0, 0.0),
    "car_alloy": ((0.72, 0.74, 0.77), 0.85, 0.25, None, 0.0, 0.0),
    "car_headlight": ((0.92, 0.94, 0.96), 0.15, 0.12, None, 0.0, 0.0),
    "car_taillight": ((0.68, 0.07, 0.06), 0.15, 0.18, None, 0.0, 0.0),
})

PIECES = {
    # name: (builder, seed, triangle budget)
    "block_tall": (block_tall, 41, 14000),
    "block_modern": (block_modern, 42, 14000),
    "parking_podium": (parking_podium, 43, 14000),
    "garage_door": (garage_door, 51, 2000),
    "school": (school, 50, 14000),
    "basketball_court": (basketball_court, 44, 2000),
    "basketball_hoop": (basketball_hoop, 45, 2000),
    "swing_set": (swing_set, 46, 4000),
    "slide": (slide, 47, 4000),
    "lamp_post": (lamp_post, 48, 1000),
    "bench": (bench, 49, 1000),
}


# Pieces whose AO is baked into the base colour (T-038): name -> texture size.
BAKE_AO = {"block_tall": 2048, "block_modern": 2048, "school": 1024, "parking_podium": 2048}


def main():
    out = out_dir()
    only = os.environ.get("CARWARS_ONLY")
    preview = os.environ.get("CARWARS_PREVIEW")
    for name, (build, seed, budget) in PIECES.items():
        if only and name not in only.split(","):
            continue
        reset_scene()
        mats = mk.make_materials()
        objs = build(random.Random(seed), mats)
        moving = {}
        if isinstance(objs, dict):                  # static body + named moving child nodes
            moving, objs = objs["moving"], objs["body"]
        mk.bake_transforms(objs)
        obj = mk.join(objs, name) if len(objs) > 1 else objs[0]
        obj.name = name
        mk.shade_sharp(obj, 35.0)
        tris = mk.triangle_count(obj)
        export_objs = [obj]
        for child_name, parts in moving.items():
            mk.bake_transforms(parts)
            child = mk.join(parts, child_name) if len(parts) > 1 else parts[0]
            child.name = child_name
            child.parent = obj
            mk.shade_sharp(child, 35.0)
            tris += mk.triangle_count(child)
            export_objs.append(child)
        if tris > budget:
            raise SystemExit(f"{name}: {tris} triangles > budget {budget}")
        if name in BAKE_AO and os.environ.get("CARWARS_NO_BAKE") != "1":
            bake_ao_into_base_color(obj, size=BAKE_AO[name], strength=0.75,
                                    grime_strength=0.3)
        bpy.ops.object.select_all(action="DESELECT")
        for eo in export_objs:
            eo.select_set(True)
        path = os.path.join(out, f"{name}.glb")
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True,
                                  export_apply=False, export_yup=True, export_extras=False)
        print(f"generated {path} ({tris} triangles)")
        if preview:
            from _preview import render_views
            size = max(obj.dimensions)
            render_views(os.path.join(preview, name), obj.dimensions.z * 0.4, size * 1.6,
                         {"front": -35.0})


main()
