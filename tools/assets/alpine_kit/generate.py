"""Alpine kit for the Frost Pass arena (T-057). One GLB per piece in
`game/assets/generated/alpine_kit/`. Original designs, CC0. Blender Z-up; +Y = Godot -Z.
`snow` on `snow_bank` and `snow_rock` is mapped on import to `assets/look/surface_snow.tres`.

Run via: ./scripts/build-assets.sh alpine_kit   (CARWARS_PREVIEW=<dir>, CARWARS_ONLY=a,b)
"""
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bpy

import _mesh_kit as mk
from _alpine_buildings import bridge, chalet, station, tunnel_portal
from _alpine_props import (crossing_signal, rail_track, snow_bank, snow_pine_a, snow_pine_b,
                           snow_rock, snowman)
from _alpine_train import locomotive, train_wheel, wagon_box, wagon_logs, wagon_tank
from _ao_bake import bake_ao_into_base_color
from _blender_common import out_dir, reset_scene

PIECES = {
    # name: (builder, seed, triangle budget)
    "snow_pine_a": (snow_pine_a, 57, 900),
    "snow_pine_b": (snow_pine_b, 58, 900),
    "snow_rock": (snow_rock, 59, 3200),
    "snow_bank": (snow_bank, 60, 1500),
    "snowman": (snowman, 61, 2500),
    "rail_track": (rail_track, 62, 2500),
    "crossing_signal": (crossing_signal, 63, 1500),
    "chalet": (chalet, 64, 8000),
    "station": (station, 65, 9000),
    "tunnel_portal": (tunnel_portal, 66, 8000),
    "bridge": (bridge, 67, 8000),
    "locomotive": (locomotive, 68, 12000),
    "wagon_box": (wagon_box, 69, 4000),
    "wagon_tank": (wagon_tank, 70, 4000),
    "wagon_logs": (wagon_logs, 71, 4000),
    "train_wheel": (train_wheel, 72, 1200),
}
# Colour x AO baked into a texture (name -> size), T-038.
BAKE_AO = {"chalet": 1024, "station": 1024, "tunnel_portal": 1024, "bridge": 1024, "locomotive": 1024,
           "wagon_box": 512, "wagon_tank": 512, "wagon_logs": 512}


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
        mk.bake_transforms(objs)
        obj = mk.join(objs, name) if len(objs) > 1 else objs[0]
        obj.name = name
        mk.shade_sharp(obj, 35.0)
        tris = mk.triangle_count(obj)
        if tris > budget:
            raise SystemExit(f"{name}: {tris} triangles > budget {budget}")
        if name in BAKE_AO and os.environ.get("CARWARS_NO_BAKE") != "1":
            bake_ao_into_base_color(obj, size=BAKE_AO[name], grime=False, distance=3.0)
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        path = os.path.join(out, f"{name}.glb")
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True,
                                  export_apply=False, export_yup=True, export_extras=False)
        print(f"generated {path} ({tris} triangles)")
        if preview:
            from _preview import render_views
            render_views(os.path.join(preview, name), obj.dimensions.z * 0.4,
                         max(obj.dimensions) * 1.6, {"front": -35.0})


main()
