"""Bespoke integrated built-in Machine Gun (`builtin_mg`) per roster vehicle.

Every car in Car Wars has a permanent infinite straight-aim MG built directly into its chassis
(Vigilante 8 style). Each car gets its own tailored gun silhouette and mounting point on the right
front side (Blender -X = Godot +X after 180 deg Y turn; barrels point along -Y = forward).
Exported as a dedicated `builtin_mg` node so `WeaponLoadout` detects it automatically without
spawning a duplicate generic pod.
"""
import math
import bpy
from mathutils import Vector

import _mesh_kit as mk

# Exact tip of the built-in MG barrel(s) in Blender space (front = -Y, right = -X, up = +Z).
MG_MUZZLES = {
    "prototype": (-0.58, -1.42, 0.75),
    "interceptor": (-0.60, -1.45, 0.675),
    "bruiser": (-0.62, -1.58, 1.06),
    "crusher": (-0.83, -1.62, 1.06),
    "viper": (-0.54, -1.29, 0.74),
}


def _barrel(name, x, y0, y1, z, r, mats, mat="gunmetal"):
    return mk.tube(name, (x, y0, z), (x, y1, z), r, mats, mat, 10)


def _prototype_mg(mats):
    """Recessed right-fender twin-barrel muscle-car MG with armored fairing and brass ammo box."""
    p = []
    x, z = -0.58, 0.72
    p.append(mk.box("mg_mount", (x, -0.78, z - 0.045), (0.20, 0.42, 0.09), mats, "steel", 0.015))
    p.append(mk.box("mg_body", (x, -0.82, z + 0.025), (0.16, 0.38, 0.11), mats, "gunmetal", 0.015))
    p.append(mk.box("mg_ammo", (x - 0.10, -0.76, z + 0.01), (0.07, 0.18, 0.10), mats, "brass", 0.01))
    for dx in (-0.036, 0.036):
        p.append(_barrel("mg_shroud", x + dx, -0.98, -1.22, z + 0.03, 0.024, mats, "steel"))
        p.append(_barrel("mg_barrel", x + dx, -1.00, -1.36, z + 0.03, 0.015, mats, "gunmetal"))
        p.append(_barrel("mg_tip", x + dx, -1.34, -1.40, z + 0.03, 0.020, mats, "chrome"))
    return p


def _interceptor_mg(mats):
    """Sleek low-profile aerodynamic fender twin-MG with chrome flash hiders."""
    p = []
    x, z = -0.60, 0.67
    p.append(mk.box("mg_fairing", (x, -0.82, z), (0.18, 0.48, 0.09), mats, "gunmetal", 0.025))
    p.append(mk.box("mg_rib", (x, -0.80, z + 0.05), (0.06, 0.34, 0.025), mats, "chrome", 0.008))
    p.append(mk.box("mg_ammo", (x - 0.095, -0.74, z - 0.01), (0.055, 0.16, 0.08), mats, "brass", 0.01))
    for dx in (-0.038, 0.038):
        p.append(_barrel("mg_barrel", x + dx, -1.02, -1.40, z + 0.005, 0.014, mats, "gunmetal"))
        p.append(_barrel("mg_tip", x + dx, -1.36, -1.43, z + 0.005, 0.020, mats, "chrome"))
    return p


def _bruiser_mg(mats):
    """Heavy fender-mounted .50-cal M2 Browning with perforated jacket and side ammo drum."""
    p = []
    x, z = -0.62, 1.02
    p.append(mk.box("mg_base", (x, -0.78, z - 0.05), (0.20, 0.36, 0.07), mats, "steel", 0.015))
    p.append(mk.box("mg_receiver", (x, -0.84, z + 0.03), (0.15, 0.44, 0.13), mats, "gunmetal", 0.015))
    p.append(mk.cylinder("mg_drum", (x - 0.11, -0.78, z + 0.02), 0.075, 0.09, mats, "brass", "X", 14))
    p.append(_barrel("mg_jacket", x, -1.04, -1.34, z + 0.04, 0.036, mats, "steel"))
    p.append(_barrel("mg_barrel", x, -1.04, -1.52, z + 0.04, 0.020, mats, "gunmetal"))
    p.append(_barrel("mg_tip", x, -1.48, -1.56, z + 0.04, 0.028, mats, "steel"))
    return p


def _crusher_mg(mats):
    """Industrial cab-side heavy twin MG on steel bracket above right front wheel arch."""
    p = []
    x, z = -0.80, 1.06
    # Steel bracket bolting into the right cab wall
    p.append(mk.box("mg_bracket", (x + 0.08, -0.82, z - 0.02), (0.16, 0.34, 0.12), mats, "steel", 0.015))
    p.append(mk.box("mg_housing", (x - 0.03, -0.86, z + 0.01), (0.18, 0.46, 0.16), mats, "gunmetal", 0.02))
    p.append(mk.box("mg_hopper", (x - 0.03, -0.76, z + 0.12), (0.13, 0.22, 0.10), mats, "brass", 0.015))
    for dz in (-0.035, 0.035):
        p.append(_barrel("mg_shroud", x - 0.03, -1.08, -1.36, z + dz, 0.026, mats, "steel"))
        p.append(_barrel("mg_barrel", x - 0.03, -1.08, -1.56, z + dz, 0.018, mats, "gunmetal"))
        p.append(_barrel("mg_tip", x - 0.03, -1.52, -1.60, z + dz, 0.024, mats, "chrome"))
    return p


def _viper_mg(mats):
    """Roll-cage clamped light desert MG on right front A-pillar bar."""
    p = []
    x, z = -0.50, 0.72
    p.append(mk.tube("mg_clamp", (x + 0.08, -0.46, z - 0.06), (x - 0.02, -0.56, z), 0.024, mats, "steel", 8))
    p.append(mk.box("mg_body", (x - 0.04, -0.62, z + 0.01), (0.12, 0.36, 0.10), mats, "gunmetal", 0.015))
    p.append(mk.box("mg_mag", (x - 0.11, -0.58, z - 0.01), (0.06, 0.14, 0.10), mats, "brass", 0.01))
    p.append(_barrel("mg_shroud", x - 0.04, -0.78, -1.06, z + 0.02, 0.024, mats, "steel"))
    p.append(_barrel("mg_barrel", x - 0.04, -0.78, -1.24, z + 0.02, 0.014, mats, "gunmetal"))
    p.append(_barrel("mg_tip", x - 0.04, -1.20, -1.27, z + 0.02, 0.019, mats, "chrome"))
    return p


BUILDERS = {
    "prototype": _prototype_mg,
    "interceptor": _interceptor_mg,
    "bruiser": _bruiser_mg,
    "crusher": _crusher_mg,
    "viper": _viper_mg,
}


def build_builtin_mg(car_id, mats):
    """Builds the vehicle's integrated `builtin_mg` mesh + exact `mg_muzzle` Empty marker."""
    fn = BUILDERS.get(car_id)
    if fn is None:
        return None, None
    parts = fn(mats)
    mk.bake_transforms(parts)
    mg = mk.join(parts, "builtin_mg")
    mk.shade_sharp(mg, 38.0)
    bb = [mg.matrix_world @ Vector(c) for c in mg.bound_box]
    center = sum(bb, Vector((0.0, 0.0, 0.0))) / 8.0
    for v in mg.data.vertices:
        v.co -= center
    mg.data.update()
    mg.location = center
    muzzle = bpy.data.objects.new("mg_muzzle", None)
    muzzle.location = MG_MUZZLES[car_id]
    bpy.context.scene.collection.objects.link(muzzle)
    return mg, muzzle
