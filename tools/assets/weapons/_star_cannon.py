"""Compact, detailed Star Cannon Special pod (`star_cannon.glb`) for Prototype:
bolted low-profile breech with cooling ribs, twin hydraulic recoil struts, brass collars,
and a hollow muzzle brake bore with a deep dark barrel interior.
"""
import math

import _mesh_kit as mk
from _parts import bolts, hazard_band, plate, ring_y


def star_cannon(m):
    # Static mount + armoured breech (`pod`).
    p = [
        plate("foot", (0.0, -0.02, -0.045), (0.20, 0.28, 0.09), m, "gunmetal"),
        plate("base", (0.0, -0.02, 0.012), (0.24, 0.32, 0.024), m, "steel"),
        mk.box("neck", (0.0, -0.03, 0.048), (0.15, 0.22, 0.052), m, "steel", 0.008),
        mk.box("breech", (0.0, -0.04, 0.125), (0.20, 0.34, 0.13), m, "gunmetal", 0.016),
        mk.box("top_rail", (0.0, -0.04, 0.198), (0.11, 0.28, 0.022), m, "steel", 0.005),
        mk.box("rear_cap", (0.0, -0.215, 0.125), (0.16, 0.025, 0.10), m, "trim_black", 0.006),
    ]
    p += bolts("bolt", [(sx * 0.095, -0.02 + sy * 0.125) for sx in (-1, 1) for sy in (-1, 1)],
               m, radius=0.013, z=0.024)
    p += hazard_band("haz", -0.075, 0.075, -0.229, 0.09, 0.155, m, n=6)
    # Side cooling ribs + gold accent plates + twin hydraulic recoil sleeves.
    for sx in (-1, 1):
        p.append(mk.box(f"cheek{sx}", (sx * 0.106, -0.03, 0.125), (0.016, 0.26, 0.085), m,
                        "olive", 0.004))
        p.append(mk.box(f"stripe{sx}", (sx * 0.115, -0.03, 0.125), (0.005, 0.18, 0.022), m,
                        "paint_yellow", 0.0))
        for ry in (-0.12, -0.05, 0.02, 0.09):
            p.append(mk.box(f"rib{sx}_{ry}", (sx * 0.102, ry, 0.175), (0.016, 0.016, 0.03), m,
                            "trim_black", 0.002))
        p.append(mk.cylinder(f"sleeve{sx}", (sx * 0.088, 0.15, 0.102), 0.020, 0.16, m,
                             "gunmetal", axis="Y", segments=12))
        p.append(mk.cylinder(f"rod{sx}", (sx * 0.088, 0.25, 0.102), 0.011, 0.14, m,
                             "chrome", axis="Y", segments=10))

    # Recoiling hollow barrel assembly (`barrel`).
    bz = 0.145
    # Hollow lathe profile: outer wall -> flared muzzle rim -> inner bore wall -> deep back wall.
    prof = [
        (0.0, 0.10),
        (0.068, 0.10),
        (0.064, 0.46),
        (0.078, 0.48),
        (0.078, 0.56),
        (0.052, 0.56),  # muzzle lip outer-to-inner
        (0.048, 0.24),  # deep hollow bore inside the barrel
        (0.0, 0.24),
    ]
    barrel = [
        mk.lathe("tube", prof, 24, m, "steel", axis="Y", center=(0.0, 0.0, bz)),
        # Dark recessed bore lining so the hollow barrel mouth reads crisp and deep.
        mk.cylinder("bore_dark", (0.0, 0.26, bz), 0.046, 0.02, m, "trim_black", axis="Y",
                    segments=18),
        ring_y("collar_back", 0.18, 0.076, 0.064, 0.045, m, "gunmetal", 0.0, bz, 20),
        ring_y("collar_mid", 0.34, 0.074, 0.062, 0.036, m, "brass", 0.0, bz, 20),
        ring_y("muzzle_ring", 0.545, 0.082, 0.053, 0.034, m, "brass", 0.0, bz, 24),
    ]
    # Four muzzle-brake side vents / fins around the brass muzzle collar.
    for k in range(4):
        a = math.radians(45.0 + k * 90.0)
        cx, cz = 0.076 * math.cos(a), bz + 0.076 * math.sin(a)
        barrel.append(mk.box(f"vent{k}", (cx, 0.50, cz), (0.018, 0.055, 0.014), m,
                             "trim_black", 0.002, rot=(0.0, -a, 0.0)))
    return {"pod": p, "extras": {"barrel": barrel}}
