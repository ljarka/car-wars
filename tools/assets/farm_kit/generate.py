"""Farm kit for the Prairie Farm arena (ADR 0017, look round 2). One GLB per piece in
`game/assets/generated/farm_kit/`: `barn` (drive-through), `pond` (shallow water visual for
`arenas/prefabs/water_pool.tscn`), `silo`, `windmill`, `hay_bale`, `ranch_fence`. Original
1970s rural designs, CC0.

Run via: ./scripts/build-assets.sh farm_kit   (CARWARS_PREVIEW=<dir>, CARWARS_ONLY=a,b)
"""
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bpy
from mathutils import Matrix, Vector

import _mesh_kit as mk
from _barn import barn
from _blender_common import out_dir, reset_scene
from _farm_props import hay_bale, pond, ranch_fence, silo, windmill
from _ao_bake import bake_ao_into_base_color

PIECES = {
    # name: (builder, seed, triangle budget)
    "barn": (barn, 21, 14000),
    "pond": (pond, 22, 8000),
    "silo": (silo, 23, 8000),
    "windmill": (windmill, 24, 8000),
    "hay_bale": (hay_bale, 25, 2000),
    "ranch_fence": (ranch_fence, 26, 8000),
}
# T-038: colour x AO baked into a texture (name -> size).
BAKE_AO = {"barn": 2048, "silo": 512}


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
        export_objs = []
        if isinstance(objs, dict):
            mk.bake_transforms(objs["body"])
            obj = mk.join(objs["body"], name)
            obj.name = name
            mk.shade_sharp(obj, 35.0)
            mk.bake_transforms(objs["rotor"])
            rotor = mk.join(objs["rotor"], "rotor")
            rotor.name = "rotor"
            piv = Vector(objs["pivot"])
            rotor.data.transform(Matrix.Translation(-piv))
            rotor.location = piv
            rotor.parent = obj
            mk.shade_sharp(rotor, 35.0)
            export_objs = [obj, rotor]
            tris = mk.triangle_count(obj) + mk.triangle_count(rotor)
        else:
            mk.bake_transforms(objs)
            obj = mk.join(objs, name) if len(objs) > 1 else objs[0]
            obj.name = name
            if name != "pond":
                mk.shade_sharp(obj, 35.0)
            export_objs = [obj]
            tris = mk.triangle_count(obj)
        if tris > budget:
            raise SystemExit(f"{name}: {tris} triangles > budget {budget}")
        if name in BAKE_AO and os.environ.get("CARWARS_NO_BAKE") != "1":
            bake_ao_into_base_color(obj, size=BAKE_AO[name], grime=False, distance=3.0)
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
