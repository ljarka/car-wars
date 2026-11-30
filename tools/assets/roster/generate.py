"""Roster cars, modern-remake look (ADR 0016 item 6, look round 2): original 1970s-inspired
vehicles modelled from scratch (no kit meshes). Output per car: `<id>.glb` with a `body` node
(materials `paint`, `chrome`, `glass`, `trim_black`, `headlight`, `taillight`, ...) and four wheel
nodes `wheel-{front,back}-{left,right}` pivoted at the wheel centre. Same space as the Kenney car
kit (front -Y in Blender = +Z in glTF, wheel radius 0.30), so `prototype_visual.gd` keeps working.

Run via: ./scripts/build-assets.sh roster   (add `-- --preview <dir>` through CARWARS_PREVIEW)
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bpy

import _mesh_kit as mk
from _blender_common import out_dir, reset_scene
from _body import build_body, chrome_bumper, keep_materials_used, round_light
from _wheels import place_wheels

CAR_TRI_BUDGET = 16000

MUSCLE = {
    "paint": (0.62, 0.13, 0.03),
    "tuck": 0.05, "crown": 0.025,
    # (y, half_width, z_bottom, z_belt, z_top_centre)
    "stations": [
        (-1.33, 0.64, 0.30, 0.58, 0.57),
        (-1.29, 0.70, 0.25, 0.64, 0.63),
        (-1.15, 0.735, 0.22, 0.68, 0.665),
        (-0.86, 0.745, 0.22, 0.70, 0.685),
        (-0.55, 0.745, 0.22, 0.71, 0.70),
        (-0.25, 0.735, 0.21, 0.715, 0.71),
        (0.10, 0.73, 0.21, 0.715, 0.71),
        (0.45, 0.755, 0.21, 0.725, 0.72),
        (0.82, 0.765, 0.22, 0.735, 0.725),
        (1.12, 0.755, 0.23, 0.735, 0.735),
        (1.28, 0.72, 0.26, 0.73, 0.75),
        (1.34, 0.66, 0.31, 0.70, 0.74),
    ],
    "greenhouse": {
        "z_base": 0.70, "z_roof": 1.04, "w_base": 0.67, "w_roof": 0.57, "frame": 0.04,
        "y_base": (-0.44, 0.52, 1.04), "y_roof": (-0.06, 0.38), "deck_drop": 0.0,
    },
    "front_axle_y": -0.84, "rear_axle_y": 0.84,
    "wheel_x": 0.60, "wheel_z": 0.30, "wheel_radius": 0.30,
    "front_tyre_w": 0.26, "rear_tyre_w": 0.32,
    "arch_radius": 0.37, "arch_inner_x": 0.42,
}


def muscle_details(spec, mats):
    p = []
    # Nose: dark grille with chrome surround and quad round headlights.
    p.append(mk.box("grille", (0.0, -1.315, 0.47), (1.12, 0.06, 0.17), mats, "trim_black", 0.02))
    p.append(mk.box("grille_bar", (0.0, -1.345, 0.47), (0.50, 0.02, 0.025), mats, "chrome", 0.008))
    for x in (0.30, 0.47):
        for sx in (1.0, -1.0):
            p += round_light("headlight", sx * x, -1.335, 0.47, 0.058, mats)
    p += chrome_bumper("bumper_f", -1.38, 0.33, 0.62, mats, front=True)
    # Hood: raised power bulge with a scoop.
    p.append(mk.box("bulge", (0.0, -0.80, 0.70), (0.46, 0.80, 0.06), mats, "paint", 0.03,
                    rot=(0.03, 0.0, 0.0)))
    p.append(mk.box("scoop", (0.0, -0.78, 0.76), (0.30, 0.34, 0.09), mats, "paint", 0.03))
    p.append(mk.box("scoop_mouth", (0.0, -0.955, 0.765), (0.24, 0.02, 0.055), mats, "trim_black",
                    0.01))
    # Rear: full-width tail-light bar, chrome bumper, ducktail lip.
    p.append(mk.box("tail_housing", (0.0, 1.335, 0.60), (1.18, 0.05, 0.13), mats, "trim_black",
                    0.015))
    for sx in (1.0, -1.0):
        p.append(mk.box("taillight", (sx * 0.33, 1.36, 0.60), (0.46, 0.02, 0.09), mats,
                        "taillight", 0.008))
    p += chrome_bumper("bumper_r", 1.39, 0.36, 0.62, mats, front=False)
    p.append(mk.box("ducktail", (0.0, 1.30, 0.765), (1.30, 0.10, 0.035), mats, "paint", 0.015,
                    rot=(-0.35, 0.0, 0.0)))
    for sx in (1.0, -1.0):
        p.append(mk.cylinder("sidepipe", (sx * 0.785, -0.05, 0.25), 0.045, 1.0, mats, "chrome",
                             axis="Y", segments=12))
        p.append(mk.box("mirror", (sx * 0.74, -0.34, 0.78), (0.08, 0.05, 0.05), mats, "chrome",
                        0.015))
        p.append(mk.box("rocker", (sx * 0.735, 0.0, 0.27), (0.03, 1.05, 0.05), mats,
                        "trim_black", 0.01))
        # Door shut lines and handle, side marker lights.
        for y in (-0.42, 0.50):
            p.append(mk.box("door_seam", (sx * 0.737, y, 0.50), (0.012, 0.008, 0.40), mats,
                            "trim_black", 0.0))
        p.append(mk.box("handle", (sx * 0.742, 0.40, 0.64), (0.012, 0.09, 0.022), mats, "chrome",
                        0.005))
        p.append(mk.box("marker_f", (sx * 0.735, -1.20, 0.52), (0.012, 0.08, 0.035), mats,
                        "amber", 0.004))
        p.append(mk.box("marker_r", (sx * 0.755, 1.22, 0.55), (0.012, 0.08, 0.035), mats,
                        "taillight", 0.004))
        for y in (spec["front_axle_y"], spec["rear_axle_y"]):
            p.append(arch_flare(sx, y, spec, mats))
    # Rear-window louvers (black slats following the fastback slope).
    import math
    g = spec["greenhouse"]
    y0, z0 = g["y_roof"][1], g["z_roof"] - 0.01
    y1, z1 = g["y_base"][2], g["z_base"]
    slope = math.atan2(z1 - z0, y1 - y0)
    for i in range(7):
        t = 0.12 + 0.11 * i
        w = g["w_roof"] + (g["w_base"] * 0.94 - g["w_roof"]) * t
        y, z = y0 + (y1 - y0) * t, z0 + (z1 - z0) * t + 0.022
        p.append(mk.box("louver", (0.0, y, z), (2 * w - 0.12, 0.055, 0.012), mats, "trim_black",
                        0.0, rot=(slope + 0.35, 0.0, 0.0)))
    # Single wide racing stripe on the hood bulge and roof (sits on the surfaces).
    p.append(mk.box("stripe_bulge", (0.0, -0.80, 0.7325), (0.20, 0.79, 0.006), mats, "stripe",
                    0.0, rot=(0.03, 0.0, 0.0)))
    p.append(mk.box("stripe_roof", (0.0, 0.16, 1.043), (0.20, 0.40, 0.006), mats, "stripe", 0.0))
    return p


def arch_flare(sx, y, spec, mats):
    """Half-ring lip around a wheel arch (slight fender flare)."""
    import math
    import bmesh
    r_in, r_out, z = spec["arch_radius"] + 0.005, spec["arch_radius"] + 0.05, spec["wheel_z"]
    x_in, x_out = spec["arch_inner_x"] + 0.30, spec["arch_inner_x"] + 0.345
    bm = bmesh.new()
    rings = []
    steps = 16
    for i in range(steps + 1):
        a = math.radians(8.0 + 164.0 * i / steps)
        c, s = math.cos(a), math.sin(a)
        prof = [(x_in, r_out), (x_out, r_out - 0.01), (x_out, r_in), (x_in, r_in)]
        rings.append([bm.verts.new((sx * px, y + pr * c, z + pr * s)) for px, pr in prof])
    for a, b in zip(rings, rings[1:]):
        for k in range(4):
            bm.faces.new((a[k], a[(k + 1) % 4], b[(k + 1) % 4], b[k]))
    bm.faces.new(rings[0])
    bm.faces.new(list(reversed(rings[-1])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return mk.new_object("flare", bm, ["paint"], mats)


CARS = {"prototype": (MUSCLE, muscle_details)}


def build_car(car_id, out):
    reset_scene()
    spec, details = CARS[car_id]
    mats = mk.make_materials({"paint": spec["paint"]})
    shell = build_body(spec, mats)
    parts = details(spec, mats)
    mk.bake_transforms(shell + parts)
    body = mk.join(shell + parts, "body")
    mk.shade_sharp(body, 38.0)
    keep_materials_used(body)
    wheels = place_wheels(spec, mats)
    tris = mk.triangle_count(body) + sum(mk.triangle_count(w) for w in wheels)
    if tris > CAR_TRI_BUDGET:
        raise SystemExit(f"{car_id}: {tris} triangles > budget {CAR_TRI_BUDGET}")
    bpy.ops.object.select_all(action="DESELECT")
    for o in [body] + wheels:
        o.select_set(True)
    path = os.path.join(out, f"{car_id}.glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True,
                              export_apply=True, export_yup=True, export_extras=False)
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
