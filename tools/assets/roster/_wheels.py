"""1970s wheels (look round 2): fat tyre with tread blocks and sidewall roll, deep chrome lip,
dark dish with 5 slots, centre cap. Built at the origin (axle = X) and placed by the caller, so
the object pivot is the wheel centre (the game spins `rotation.x`).
"""
import math

import _mesh_kit as mk

WHEEL_NAMES = ("wheel-front-left", "wheel-front-right", "wheel-back-left", "wheel-back-right")


def build_wheel(name, mats, radius=0.30, width=0.30, outward=1.0, rim_style="slot",
                tread="street", white_letters=False):
    """`outward` = +1 for a left wheel (face points +X), -1 for a right wheel."""
    hw = width / 2
    o = outward
    # Tyre: (radius, x offset); rounded shoulders, tread on the outer band.
    tyre_profile = [
        (radius * 0.66, -hw * o), (radius * 0.86, -hw * 1.02 * o), (radius * 0.97, -hw * 0.9 * o),
        (radius, -hw * 0.55 * o), (radius, 0.0), (radius, hw * 0.55 * o),
        (radius * 0.97, hw * 0.9 * o), (radius * 0.86, hw * 1.02 * o), (radius * 0.66, hw * o),
    ]

    def street(seg, k):
        return 0.012 if (seg % 2 == 0 and 3 <= k <= 5) else 0.0

    def offroad(seg, k):  # staggered lugs reaching over the shoulders
        if 2 <= k <= 6 and seg % 2 == 0:
            return 0.03 if (k in (2, 3) and seg % 4 == 0) or (k in (5, 6) and seg % 4 == 2) \
                or k == 4 else 0.0
        return 0.0

    bumps = offroad if tread == "offroad" else street
    if tread == "chunky":
        # Lugged truck / off-road tyre: round carcass, the tread blocks are a normal-mapped texture
        # cut into the rubber in game (`TyreTread`), not geometry (reads as grooves, not cogs).
        tyre = mk.lathe(name + "_tyre", tyre_profile, 48, mats, "tyre_lug", axis="X", uv=True)
    else:
        tyre = mk.lathe(name + "_tyre", tyre_profile, 48, mats, "rubber", axis="X", bumps=bumps)
    rr = radius * 0.66
    face = hw * o
    letters = None
    if white_letters:
        # T-043: raised white-letter band on the outer sidewall (1970s muscle tyres).
        letters = mk.lathe(name + "_letters", [
            (radius * 0.75, hw * 1.012 * o), (radius * 0.76, hw * 1.024 * o),
            (radius * 0.82, hw * 1.03 * o), (radius * 0.83, hw * 1.02 * o),
        ], 48, mats, "stripe", axis="X")
    # Rim: chrome lip, deep dish down to a dark face, hub.
    lip = mk.lathe(name + "_lip", [
        (rr * 1.04, face * 0.96), (rr * 1.0, face * 1.02), (rr * 0.90, face * 1.0),
        (rr * 0.86, face * 0.70),
    ], 40, mats, "chrome", axis="X")
    dish = mk.lathe(name + "_dish", [
        (rr * 0.86, face * 0.70), (rr * 0.30, face * 0.62), (0.0, face * 0.62),
    ], 32, mats, "rim_dark", axis="X")
    parts = [tyre, lip, dish] + ([letters] if letters is not None else [])
    spokes = 5
    for i in range(spokes):
        ang = 2 * math.pi * i / spokes
        mid = rr * 0.55
        spoke = mk.box(name + "_spoke", (face * 0.70, mid * math.cos(ang), mid * math.sin(ang)),
                       (0.03, 0.055, rr * 0.62), mats, "chrome", 0.012,
                       rot=(ang - math.pi / 2, 0.0, 0.0))
        parts.append(spoke)
    cap = mk.cylinder(name + "_cap", (face * 0.74, 0.0, 0.0), rr * 0.22, 0.05, mats, "chrome",
                      axis="X", segments=14, bevel_w=0.01)
    parts.append(cap)
    if rim_style == "steel":
        for p in parts[3:]:
            p.data.materials[0] = mats["rim_dark"]
    mk.bake_transforms(parts)
    return mk.join(parts, name)


def place_wheels(spec, mats):
    wheels = []
    for name in WHEEL_NAMES:
        left = name.endswith("left")
        front = "front" in name
        width = spec["front_tyre_w"] if front else spec["rear_tyre_w"]
        w = build_wheel(name, mats, spec["wheel_radius"], width, 1.0 if left else -1.0,
                        spec.get("rim_style", "slot"), spec.get("tread", "street"),
                        spec.get("white_letters", False))
        mk.shade_sharp(w, 40.0)
        w.location = ((1.0 if left else -1.0) * spec["wheel_x"],
                      spec["front_axle_y"] if front else spec["rear_axle_y"], spec["wheel_z"])
        wheels.append(w)
    return wheels
