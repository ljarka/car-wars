"""Standard Weapon pods (weapon look pass, after T-011): detailed, chunky 1970s-military
weapon hardware that bolts onto the car (Vigilante-8-style readability from the chase camera).
Output: `<weapon>.glb`, one `pod` mesh each. Space: Blender Z-up, the weapon faces +Y (exported
as Godot -Z = car forward), z = 0 is the car surface — the base plate rests on the
`HoodMount` / `RoofMount` / `TrunkMount` marker, so nothing floats.

Pods: `autocannon`, `mine_dropper` (`_guns.py`), `sky_mortar`, `homing_missile`, `rocket_salvo`
(`_launchers.py`).

Run via: ./scripts/build-assets.sh weapons   (CARWARS_PREVIEW=<dir> renders, CARWARS_ONLY=a,b)
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bpy

import _mesh_kit as mk
from _blender_common import out_dir, reset_scene
from _guns import autocannon, mine_dropper
from _launchers import homing_missile, rocket_salvo, sky_mortar

POD_TRI_BUDGET = 6000

# pod id: (builder, scale). Scale > 1 exaggerates the hardware so it reads on a phone from the
# chase camera; the muzzle constants in game/sim/weapons/*.gd (`MUZZLE`) include it.
PODS = {
    "autocannon": (autocannon, 1.3),
    "mine_dropper": (mine_dropper, 1.15),
    "sky_mortar": (sky_mortar, 1.15),
    "homing_missile": (homing_missile, 1.3),
    "rocket_salvo": (rocket_salvo, 1.35),
}


def _drop_unused_materials(obj):
    used = {p.material_index for p in obj.data.polygons}
    for idx in sorted(range(len(obj.data.materials)), reverse=True):
        if idx not in used:
            obj.active_material_index = idx
            bpy.context.view_layer.objects.active = obj
            bpy.ops.object.material_slot_remove()


def build_pod(pod_id, out):
    reset_scene()
    mats = mk.make_materials()
    builder, scale = PODS[pod_id]
    parts = builder(mats)
    mk.bake_transforms(parts)
    pod = mk.join(parts, "pod")
    pod.scale = (scale, scale, scale)
    mk.bake_transforms([pod])
    mk.shade_sharp(pod, 40.0)
    _drop_unused_materials(pod)
    tris = mk.triangle_count(pod)
    if tris > POD_TRI_BUDGET:
        raise SystemExit(f"{pod_id}: {tris} triangles > budget {POD_TRI_BUDGET}")
    bpy.ops.object.select_all(action="DESELECT")
    pod.select_set(True)
    path = os.path.join(out, f"{pod_id}.glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True,
                              export_apply=True, export_yup=True, export_extras=False)
    print(f"generated {path} ({tris} triangles)")
    preview = os.environ.get("CARWARS_PREVIEW")
    if preview:
        from _preview import render_views
        render_views(os.path.join(preview, pod_id), 0.15, 1.6)


def main():
    out = out_dir()
    only = os.environ.get("CARWARS_ONLY")
    for pod_id in PODS:
        if only and pod_id not in only.split(","):
            continue
        build_pod(pod_id, out)


main()
