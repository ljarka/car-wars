"""Procedural 5-stage physical damage for roster cars (Blender glTF export):
1. Splits iconic exterior parts into 3 named child meshes (`detach_1`, `detach_2`, `detach_3`)
   pivoted at their own center so Godot can bend them at stage N and tear them off at stage N+1.
2. Adds 4 glTF Shape Keys (`dmg_1`, `dmg_2`, `dmg_3`, `dmg_4`) on `body` with progressive 3D
   crumpling: pushed-in front/rear, buckled hood, asymmetric fender/door dents, and roof crush.
"""
import math
import bpy
from mathutils import Vector

import _mesh_kit as mk

# Per-car spatially compact part groups: detach_1 (bends @1, off @2), detach_2 (@2/@3), detach_3 (@3/@4).
DETACH_GROUPS = {
    "prototype": [
        ("sidepipe",),
        ("scoop",),
        ("grille", "bumper_f"),
    ],
    "interceptor": [
        ("sidepipe",),
        ("wing",),
        ("blower", "stack"),
    ],
    "bruiser": [
        ("bull_",),
        ("step",),
        ("roll_", "spot"),
    ],
    "crusher": [
        ("mirror",),
        ("plow",),
        # Keep the long side rails, rear grab rails, and exhaust stack attached. Grouping them
        # around one centroid made the rear grab rails swing free before they tore off.
        ("rear_beacon", "grab_bar"),
    ],
    "viper": [
        ("pipe", "megaphone"),
        ("air_filter",),
        ("pod", "tube", "tip"),
    ],
}

# Crusher's long grab rails are kept out of the body's morph targets so they stay bolted on until
# the wreck stage. The rig hides this whole static mesh at stage 4.
FIXED_GROUPS = {
    "crusher": [("rail", "grab_rail")],
}


def _group_index(car_id, obj_name):
    base = obj_name.split(".")[0]
    for idx, prefixes in enumerate(DETACH_GROUPS.get(car_id, [])):
        for pref in prefixes:
            if base == pref or base.startswith(pref):
                return idx
    return -1


def _fixed_group(car_id, obj_name):
    base = obj_name.split(".")[0]
    return any(base == pref or base.startswith(pref)
               for prefixes in FIXED_GROUPS.get(car_id, []) for pref in prefixes)


def split_detachables(car_id, parts):
    """Separates body parts, damage-detach groups, and static parts hidden only at WRECKED."""
    keep = []
    fixed = []
    buckets = [[], [], []]
    for obj in parts:
        if _fixed_group(car_id, obj.name):
            fixed.append(obj)
            continue
        gi = _group_index(car_id, obj.name)
        if gi >= 0:
            buckets[gi].append(obj)
        else:
            keep.append(obj)
    detached = []
    for idx, objs in enumerate(buckets):
        if not objs:
            continue
        mk.bake_transforms(objs)
        merged = mk.join(objs, f"detach_{idx + 1}")
        mk.shade_sharp(merged, 38.0)
        # Pivot at bounding-box center so bending/tilting in Godot rotates around the part itself
        bb = [merged.matrix_world @ Vector(c) for c in merged.bound_box]
        center = sum(bb, Vector((0.0, 0.0, 0.0))) / 8.0
        for v in merged.data.vertices:
            v.co -= center
        merged.data.update()
        merged.location = center
        detached.append(merged)
    if fixed:
        mk.bake_transforms(fixed)
        fixed = [mk.join(fixed, "fixed_rails")]
    return keep, detached, fixed


def add_dent_shape_keys(body, car_id):
    """Adds `Basis` + 4 progressive 3D crumple Shape Keys (`dmg_1`..`dmg_4`) on `body`."""
    seed = sum(ord(c) * (i + 1) for i, c in enumerate(car_id)) % 97
    mesh = body.data
    if not mesh.vertices:
        return
    xs = [v.co.x for v in mesh.vertices]
    ys = [v.co.y for v in mesh.vertices]
    zs = [v.co.z for v in mesh.vertices]
    min_y, max_y = min(ys), max(ys)
    min_z, max_z = min(zs), max(zs)
    max_x = max(abs(min(xs)), abs(max(xs)), 0.1)
    y_span = max(max_y - min_y, 0.1)
    z_span = max(max_z - min_z, 0.1)

    body.shape_key_add(name="Basis", from_mix=False)
    # 4 progressive stages: (strength, front_crumple, side_dent, hood_buckle, roof_crush)
    stages = [
        ("dmg_1", 0.055, 0.06, 0.05, 0.025, 0.00),
        ("dmg_2", 0.110, 0.13, 0.10, 0.060, 0.03),
        ("dmg_3", 0.175, 0.21, 0.15, 0.100, 0.08),
        ("dmg_4", 0.250, 0.30, 0.21, 0.140, 0.16),
    ]
    for name, amp, front_push, side_push, hood_up, roof_drop in stages:
        sk = body.shape_key_add(name=name, from_mix=False)
        for i, v in enumerate(mesh.vertices):
            p = v.co.copy()
            # Normalized coords: ny in [0=front(-Y), 1=rear(+Y)], nz in [0=bottom, 1=top]
            ny = (p.y - min_y) / y_span
            nz = (p.z - min_z) / z_span
            nx = p.x / max_x
            # Deterministic organic crumple ripples
            w1 = math.sin(p.y * 5.3 + p.z * 4.1 + seed) * math.cos(p.x * 4.7 + seed * 0.5)
            w2 = math.cos(p.y * 8.1 - p.x * 6.2 + seed * 1.3)
            # 1. Front nose crumple (inward +Y and slightly upward)
            front_w = max(0.0, 1.0 - ny * 3.2)
            p.y += front_w * front_push * (0.7 + 0.5 * abs(w1))
            p.z += front_w * hood_up * (0.5 + 0.5 * w2)
            # 2. Asymmetric side/fender dents (stronger on right-front & left-rear)
            side_w = max(0.0, abs(nx) - 0.55) / 0.45
            dent_mask = max(0.0, math.sin(ny * 4.5 + (0.6 if nx > 0 else 2.2) + seed * 0.2))
            p.x -= math.copysign(side_w * dent_mask * side_push * (0.6 + 0.4 * abs(w2)), p.x)
            # 3. Hood buckle upward in front-mid upper zone
            if 0.12 < ny < 0.45 and 0.35 < nz < 0.72:
                p.z += hood_up * (0.5 + 0.5 * w1)
            # 4. Roof/cab cave-in at heavy & wreck stages
            if roof_drop > 0.0 and nz > 0.72:
                roof_w = (nz - 0.72) / 0.28
                p.z -= roof_w * roof_drop * (0.65 + 0.35 * abs(w1))
                p.x += roof_w * roof_drop * 0.35 * (1.0 if (seed % 2 == 0) else -1.0)
            # 5. Subtle general jagged distortion so flat panels lose showroom crispness
            p.x += w1 * amp * 0.18
            p.y += w2 * amp * 0.14
            sk.data[i].co = p
