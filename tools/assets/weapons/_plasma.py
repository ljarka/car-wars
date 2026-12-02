"""Compact Twin Plasma Emitter pod (`plasma_emitter.glb`) for Interceptor's Special:
bolted low-profile housing, side brass capacitor cells, cooling fins, glowing cyan plasma coils,
and a hollow emitter barrel with a recessed cyan laser lens.
"""
import bpy

import _mesh_kit as mk
from _parts import bolts, plate, ring_y


def _cyan_mat():
    mat = bpy.data.materials.new("plasma_cyan")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.18, 0.92, 1.0, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.15
    if "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = (0.15, 0.90, 1.0, 1.0)
        bsdf.inputs["Emission Strength"].default_value = 4.5
    return mat


def plasma_emitter(m):
    mats = dict(m)
    mats["plasma_cyan"] = _cyan_mat()
    bz = 0.085
    p = [
        plate("foot", (0.0, -0.02, -0.04), (0.13, 0.22, 0.08), mats, "gunmetal"),
        plate("base", (0.0, -0.02, 0.010), (0.16, 0.25, 0.020), mats, "steel"),
        mk.box("housing", (0.0, -0.03, 0.072), (0.13, 0.26, 0.095), mats, "gunmetal", 0.012),
        mk.box("top_cap", (0.0, -0.03, 0.125), (0.08, 0.20, 0.018), mats, "steel", 0.004),
        mk.box("rear_vent", (0.0, -0.165, 0.072), (0.10, 0.02, 0.07), mats, "trim_black", 0.004),
    ]
    p += bolts("bolt", [(sx * 0.062, -0.02 + sy * 0.095) for sx in (-1, 1) for sy in (-1, 1)],
               mats, radius=0.009, z=0.020)
    for sx in (-1, 1):
        p.append(mk.cylinder(f"cap{sx}", (sx * 0.078, -0.04, 0.068), 0.024, 0.16, mats,
                             "brass", axis="Y", segments=12))
        p.append(mk.cylinder(f"glow{sx}", (sx * 0.078, 0.05, 0.068), 0.016, 0.03, mats,
                             "plasma_cyan", axis="Y", segments=10))
    # Hollow emitter barrel + cyan accelerator coils + recessed glowing lens.
    prof = [
        (0.0, 0.08),
        (0.042, 0.08),
        (0.038, 0.30),
        (0.048, 0.315),
        (0.048, 0.36),
        (0.032, 0.36),
        (0.030, 0.18),
        (0.0, 0.18),
    ]
    p.append(mk.lathe("barrel", prof, 20, mats, "steel", axis="Y", center=(0.0, 0.0, bz)))
    p.append(mk.cylinder("lens", (0.0, 0.20, bz), 0.028, 0.02, mats, "plasma_cyan", axis="Y",
                         segments=16))
    for i, cy in enumerate((0.15, 0.22, 0.285)):
        p.append(ring_y(f"coil{i}", cy, 0.049, 0.039, 0.022, mats, "plasma_cyan", 0.0, bz, 18))
    p.append(ring_y("muzzle_lip", 0.352, 0.052, 0.033, 0.022, mats, "chrome", 0.0, bz, 20))
    return p
