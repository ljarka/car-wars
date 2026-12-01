"""Hood Auto-Cannon (twin gatling on a turret ring) and trunk Mine Dropper (open magazine with
three live mines, rear chute). Each builder returns a list of parts (see _parts.py space)."""
import math

import _mesh_kit as mk
from _parts import bolts, hazard_band, plate, ring_y


def autocannon(m):
    p = [
        plate("foot", (0.0, -0.02, -0.06), (0.26, 0.32, 0.12), m, "gunmetal"),
        plate("base", (0.0, -0.02, 0.018), (0.30, 0.36, 0.036), m),
        mk.cylinder("ring", (0.0, 0.0, 0.055), 0.12, 0.04, m, "trim_black", axis="Z", segments=24),
        mk.cylinder("ring_lip", (0.0, 0.0, 0.08), 0.13, 0.012, m, "steel", axis="Z", segments=24),
    ]
    p += bolts("bolt", [(sx * 0.12, sy * 0.15) for sx in (-1, 1) for sy in (-1, 1)], m, z=0.036)
    for sx in (-1, 1):  # trunnion yoke cheeks + pins
        p.append(mk.box(f"cheek{sx}", (sx * 0.105, 0.0, 0.14), (0.026, 0.15, 0.13), m, "olive",
                        0.01))
        p.append(mk.cylinder(f"pin{sx}", (sx * 0.125, 0.0, 0.16), 0.03, 0.02, m, "chrome",
                             axis="X", segments=12))
    # Receiver with a ribbed top cover and a rear grip block.
    p.append(mk.box("receiver", (0.0, -0.01, 0.17), (0.17, 0.34, 0.12), m, "gunmetal", 0.018))
    for i in range(5):
        p.append(mk.box(f"rib{i}", (0.0, -0.13 + i * 0.055, 0.236), (0.15, 0.018, 0.016), m,
                        "steel", 0.004))
    p.append(mk.box("grip", (0.0, -0.2, 0.15), (0.11, 0.06, 0.09), m, "trim_black", 0.012))
    # Twin barrels: ventilated shroud, bare barrel, slotted muzzle brake.
    for sx in (-1, 1):
        x = sx * 0.045
        shroud = [(0.0, 0.15), (0.036, 0.15)]
        for k in range(7):
            y = 0.17 + k * 0.055
            shroud += [(0.036, y), (0.031, y + 0.012), (0.031, y + 0.04), (0.036, y + 0.052)]
        shroud += [(0.036, 0.55), (0.0, 0.55)]
        p.append(mk.lathe(f"shroud{sx}", shroud, 14, m, "gunmetal", axis="Y", center=(x, 0, 0.17)))
        p.append(mk.cylinder(f"barrel{sx}", (x, 0.6, 0.17), 0.02, 0.12, m, "steel", axis="Y",
                             segments=12))
        p.append(ring_y(f"brake{sx}", 0.695, 0.03, 0.013, 0.07, m, "gunmetal", x, 0.17, 14))
        for sz in (-1, 1):
            p.append(mk.box(f"slot{sx}{sz}", (x, 0.695, 0.17 + sz * 0.031), (0.05, 0.022, 0.006),
                            m, "trim_black", 0.0))
    p.append(mk.box("clamp", (0.0, 0.52, 0.17), (0.15, 0.03, 0.05), m, "steel", 0.006))
    # Ammo box on the left with a feed chute into the receiver.
    p.append(mk.box("ammo", (-0.17, -0.05, 0.14), (0.1, 0.17, 0.11), m, "olive", 0.012))
    p.append(mk.box("ammo_lid", (-0.17, -0.05, 0.198), (0.104, 0.174, 0.012), m, "steel", 0.003))
    p.append(mk.box("ammo_band", (-0.17, -0.05, 0.14), (0.104, 0.025, 0.112), m,
                    "paint_yellow", 0.0))
    p.append(mk.tube("chute", (-0.14, 0.0, 0.185), (-0.07, 0.02, 0.2), 0.022, m, "trim_black"))
    # Reflex sight.
    p.append(mk.box("sight", (0.0, 0.02, 0.26), (0.04, 0.07, 0.04), m, "trim_black", 0.006))
    p.append(mk.box("sight_glass", (0.0, 0.055, 0.268), (0.034, 0.004, 0.026), m, "glass", 0.0))
    return p


def _mine(name, x, y, z, m):
    prof = [(0.0, 0.0), (0.085, 0.0), (0.1, 0.012), (0.1, 0.028), (0.085, 0.042), (0.05, 0.055),
            (0.0, 0.058)]
    p = [mk.lathe(f"{name}_shell", prof, 20, m, "olive", axis="Z", center=(x, y, z))]
    p.append(mk.cylinder(f"{name}_band", (x, y, z + 0.02), 0.102, 0.012, m, "paint_yellow",
                         axis="Z", segments=20))
    p.append(mk.cylinder(f"{name}_cap", (x, y, z + 0.064), 0.024, 0.016, m, "amber", axis="Z",
                         segments=12))
    for k in range(3):  # tripwire prongs
        a = math.radians(30 + k * 120)
        p.append(mk.tube(f"{name}_prong{k}", (x + 0.03 * math.cos(a), y + 0.03 * math.sin(a), z + 0.05),
                         (x + 0.06 * math.cos(a), y + 0.06 * math.sin(a), z + 0.085), 0.005, m,
                         "chrome", 6))
    return p


def mine_dropper(m):
    p = [plate("foot", (0.0, 0.0, -0.06), (0.58, 0.32, 0.12), m, "gunmetal"),
         plate("frame", (0.0, 0.0, 0.015), (0.62, 0.36, 0.03), m)]
    p += bolts("bolt", [(sx * 0.27, sy * 0.14) for sx in (-1, 1) for sy in (-1, 1)], m, z=0.03)
    # Open magazine tray: floor + low walls, three mines in a row.
    p.append(mk.box("tray", (0.0, 0.02, 0.05), (0.56, 0.26, 0.04), m, "gunmetal", 0.01))
    for sy in (-1, 1):
        p.append(mk.box(f"wall{sy}", (0.0, 0.02 + sy * 0.125, 0.1), (0.56, 0.018, 0.08), m,
                        "olive", 0.006))
    for sx in (-1, 1):
        p.append(mk.box(f"end{sx}", (sx * 0.272, 0.02, 0.1), (0.018, 0.26, 0.08), m, "olive",
                        0.006))
    for i, x in enumerate((-0.17, 0.0, 0.17)):
        p += _mine(f"mine{i}", x, 0.02, 0.07, m)
    for sy in (-1, 1):  # chrome guard rails
        p.append(mk.tube(f"rail{sy}", (-0.27, 0.02 + sy * 0.125, 0.165),
                         (0.27, 0.02 + sy * 0.125, 0.165), 0.01, m, "chrome", 8))
        for sx in (-1, 1):
            p.append(mk.tube(f"post{sy}{sx}", (sx * 0.27, 0.02 + sy * 0.125, 0.14),
                             (sx * 0.27, 0.02 + sy * 0.125, 0.165), 0.01, m, "chrome", 8))
    # Rear drop chute (points backwards, -Y) with hazard stripes and a hinge.
    p.append(mk.box("chute", (0.0, -0.17, 0.06), (0.24, 0.12, 0.05), m, "trim_black", 0.008,
                    rot=(math.radians(-18), 0.0, 0.0)))
    for sx in (-1, 1):
        p.append(mk.box(f"guide{sx}", (sx * 0.125, -0.17, 0.08), (0.012, 0.12, 0.06), m, "steel",
                        0.003, rot=(math.radians(-18), 0.0, 0.0)))
    p.append(mk.cylinder("hinge", (0.0, -0.122, 0.048), 0.014, 0.26, m, "chrome", axis="X",
                         segments=10))
    p += hazard_band("haz", -0.27, 0.27, -0.118, 0.075, 0.13, m, n=9)
    for sx in (-1, 1):  # rear warning lamps
        p.append(mk.cylinder(f"lamp{sx}", (sx * 0.24, -0.15, 0.05), 0.022, 0.03, m, "taillight",
                             axis="Y", segments=12))
    return p
