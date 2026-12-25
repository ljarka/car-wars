"""Island kit for the Paradise Island arena (T-060). One GLB per piece in
`game/assets/generated/island_kit/`. Original designs, CC0. Blender Z-up; +Y = Godot -Z.
Materials `foliage`, `island_rock` and `driftwood` are mapped on import to `assets/look/`.

Run via: ./scripts/build-assets.sh island_kit   (CARWARS_PREVIEW=<dir>, CARWARS_ONLY=a,b)
"""
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bpy

import _mesh_kit as mk
from _blender_common import out_dir, reset_scene
from _flora import beach_grass, fern, jungle_bush, palm_a, palm_b, palm_c
from _rocks import rock_arch, sea_stack_a, sea_stack_b, shore_rock
from _wreck import drift_log, plank_ramp, wreck_bow, wreck_stern

PIECES = {
    # name: (builder, seed, triangle budget, sharp angle)
    "palm_a": (palm_a, 60, 1500, 80.0),
    "palm_b": (palm_b, 61, 1500, 80.0),
    "palm_c": (palm_c, 62, 1500, 80.0),
    "jungle_bush": (jungle_bush, 63, 400, 80.0),
    "fern": (fern, 64, 400, 80.0),
    "beach_grass": (beach_grass, 65, 80, 80.0),
    "shore_rock": (shore_rock, 66, 1000, 48.0),
    "rock_arch": (rock_arch, 67, 2000, 48.0),
    "sea_stack_a": (sea_stack_a, 68, 4000, 55.0),
    "sea_stack_b": (sea_stack_b, 69, 4000, 55.0),
    "wreck_bow": (wreck_bow, 70, 6000, 30.0),
    "wreck_stern": (wreck_stern, 71, 6000, 30.0),
    "plank_ramp": (plank_ramp, 72, 600, 30.0),
    "drift_log": (drift_log, 73, 300, 60.0),
}


def main():
    out = out_dir()
    only = os.environ.get("CARWARS_ONLY")
    preview = os.environ.get("CARWARS_PREVIEW")
    for name, (build, seed, budget, sharp) in PIECES.items():
        if only and name not in only.split(","):
            continue
        reset_scene()
        mats = mk.make_materials()
        objs = build(random.Random(seed), mats)
        mk.bake_transforms(objs) if name.startswith("wreck") else None
        obj = mk.join(objs, name) if len(objs) > 1 else objs[0]
        obj.name = name
        mk.shade_sharp(obj, sharp)
        tris = mk.triangle_count(obj)
        if tris > budget:
            raise SystemExit(f"{name}: {tris} triangles > budget {budget}")
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        path = os.path.join(out, f"{name}.glb")
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True,
                                  export_apply=False, export_yup=True, export_extras=False)
        print(f"generated {path} ({tris} triangles)")
        if preview:
            from _preview import render_views
            render_views(os.path.join(preview, name), obj.dimensions.z * 0.45,
                         max(obj.dimensions) * 1.7, {"front": -35.0})


main()
