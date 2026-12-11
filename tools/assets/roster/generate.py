"""Roster cars, modern-remake look (ADR 0016 item 6, look round 2): original 1970s-inspired
vehicles modelled from scratch (no kit meshes). Output per car: `<id>.glb` with a `body` node
(materials `paint`, `chrome`, `glass`, `trim_black`, `headlight`, `taillight`, ...) and four wheel
nodes `wheel-{front,back}-{left,right}` pivoted at the wheel centre. Same space as the Kenney car
kit (front -Y in Blender = +Z in glTF, wheel radius 0.30), so `prototype_visual.gd` keeps working.

Cars: `prototype`, `interceptor` (`_muscle.py`), `bruiser`, `crusher` (`_trucks.py`), `viper`
(`_buggy.py`). Each module exports `{car_id: (spec, details_fn)}`.

Run via: ./scripts/build-assets.sh roster   (CARWARS_PREVIEW=<dir> renders, CARWARS_ONLY=a,b)
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bpy

import _mesh_kit as mk
from _blender_common import out_dir, reset_scene
from _body import build_body, keep_materials_used
from _buggy import BUGGIES
from _damage import add_dent_shape_keys, split_detachables
from _exhaust import build_exhausts
from _livery import build_livery_decals
from _mg import build_builtin_mg
from _mounts import build_mount_markers
from _muscle import MUSCLES
from _suspension import build_suspension
from _trucks import TRUCKS
from _wheels import place_wheels

# T-041: raised from 16 000 after a phone test (every car 4x denser, LODs off: ~+0.3 ms GPU, same
# FPS). Materials are capped instead: each one is a draw call plus a shadow draw per car.
CAR_TRI_BUDGET = 50000
CAR_MATERIAL_BUDGET = 20

CARS = {**MUSCLES, **TRUCKS, **BUGGIES}


def build_car(car_id, out):
    reset_scene()
    spec, details = CARS[car_id]
    mats = mk.make_materials({"paint": spec["paint"], **spec.get("colors", {})})
    shell = build_body(spec, mats)
    parts = details(spec, mats)
    keep_parts, detached, fixed_parts = split_detachables(car_id, parts)
    exhaust_parts, exhaust_markers = build_exhausts(car_id, mats)
    susp_parts = build_suspension(car_id, spec, mats)
    keep_parts = keep_parts + exhaust_parts + susp_parts
    mk.bake_transforms(shell + keep_parts)
    body = mk.join(shell + keep_parts, "body")
    decals = build_livery_decals(car_id, body)
    if decals:
        mk.bake_transforms(decals)
        body = mk.join([body] + decals, "body")
    mk.shade_sharp(body, 38.0)
    keep_materials_used(body)
    mount_markers = build_mount_markers(car_id, body)
    add_dent_shape_keys(body, car_id)
    for d in detached:
        keep_materials_used(d)
    for fixed in fixed_parts:
        keep_materials_used(fixed)
    mg, mg_muzzle = build_builtin_mg(car_id, mats)
    if mg is not None:
        keep_materials_used(mg)
    wheels = place_wheels(spec, mats)
    mg_objs = [o for o in (mg, mg_muzzle) if o is not None]
    all_objs = [body] + detached + fixed_parts + mg_objs + exhaust_markers + mount_markers + wheels
    tris = sum(mk.triangle_count(o) for o in all_objs if o.type == "MESH")
    if tris > CAR_TRI_BUDGET:
        raise SystemExit(f"{car_id}: {tris} triangles > budget {CAR_TRI_BUDGET}")
    used = {s.material.name for o in all_objs if o.type == "MESH" for s in o.material_slots if s.material}
    if len(used) > CAR_MATERIAL_BUDGET:
        raise SystemExit(f"{car_id}: {len(used)} materials > budget {CAR_MATERIAL_BUDGET}")
    bpy.ops.object.select_all(action="DESELECT")
    for o in all_objs:
        o.select_set(True)
    path = os.path.join(out, f"{car_id}.glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True,
                              export_apply=False, export_yup=True, export_extras=False)
    print(f"generated {path} ({tris} triangles)")
    preview = os.environ.get("CARWARS_PREVIEW")
    if preview:
        from _preview import render_views
        render_views(os.path.join(preview, car_id))


def main():
    out = out_dir()
    only = os.environ.get("CARWARS_ONLY")
    for car_id in CARS:
        if only and car_id not in only.split(","):
            continue
        build_car(car_id, out)


main()
