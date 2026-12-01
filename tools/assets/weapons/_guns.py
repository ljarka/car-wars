"""Left-fender Auto-Cannon (rotary gatling, spinning barrel node), front-right Machine Gun and
trunk Mine Dropper (open magazine with three live mines, rear chute, beacons). Builders return a
list of parts, or (parts, spin_parts, spin_axis) for a pod with a rotating node (_parts.py space)."""
import math

import _mesh_kit as mk
from _parts import bolts, hazard_band, plate, ring_y


GATLING_AXIS = (-0.12, 0.0, 0.17)  # spin axis (parallel to +Y) of the rotating barrel cluster


def autocannon(m):
    """Left-fender rotary gatling: returns (static parts, spinning barrel cluster, spin axis)."""
    ax, _, az = GATLING_AXIS
    p = [plate("foot", (0.0, -0.04, -0.06), (0.16, 0.26, 0.12), m, "gunmetal"),
         plate("base", (0.0, -0.04, 0.016), (0.2, 0.3, 0.032), m),
         mk.box("post", (0.0, -0.06, 0.08), (0.08, 0.1, 0.1), m, "gunmetal", 0.012),
         mk.box("arm", (ax / 2, -0.06, 0.15), (abs(ax) + 0.08, 0.08, 0.05), m, "olive", 0.01)]
    p += bolts("bolt", [(sx * 0.07, -0.04 + sy * 0.12) for sx in (-1, 1) for sy in (-1, 1)], m,
               z=0.032)
    # Motor housing behind the barrels, drive motor on top, ammo box on the inboard side.
    housing = [(0.0, -0.26), (0.05, -0.26), (0.065, -0.24), (0.07, -0.2), (0.07, 0.0),
               (0.062, 0.02), (0.0, 0.02)]
    p.append(mk.lathe("housing", housing, 20, m, "gunmetal", axis="Y", center=(ax, 0.0, az)))
    p.append(mk.cylinder("housing_band", (ax, -0.08, az), 0.074, 0.025, m, "paint_yellow",
                         axis="Y", segments=20))
    p.append(mk.box("motor", (ax, -0.16, az + 0.085), (0.07, 0.12, 0.06), m, "trim_black", 0.012))
    for i in range(3):
        p.append(mk.box(f"fin{i}", (ax, -0.2 + i * 0.04, az + 0.12), (0.075, 0.012, 0.012), m,
                        "steel", 0.002))
    p.append(mk.box("ammo", (0.03, -0.14, 0.17), (0.09, 0.16, 0.1), m, "olive", 0.012))
    p.append(mk.box("ammo_band", (0.03, -0.14, 0.17), (0.094, 0.025, 0.104), m, "paint_yellow",
                    0.0))
    p.append(mk.tube("chute", (0.0, -0.09, 0.19), (ax + 0.05, -0.04, az + 0.03), 0.02, m,
                     "trim_black"))
    # Spinning cluster: 6 barrels around the axis, clamp discs, bores, rear hub.
    spin = [mk.cylinder("hub", (ax, 0.04, az), 0.05, 0.05, m, "steel", axis="Y", segments=18)]
    for k in range(6):
        a = math.radians(k * 60.0)
        bx, bz = ax + 0.042 * math.cos(a), az + 0.042 * math.sin(a)
        spin.append(mk.cylinder(f"barrel{k}", (bx, 0.3, bz), 0.016, 0.52, m, "gunmetal",
                                axis="Y", segments=10))
        spin.append(mk.cylinder(f"bore{k}", (bx, 0.562, bz), 0.01, 0.006, m, "trim_black",
                                axis="Y", segments=8))
    for i, y in enumerate((0.2, 0.42)):
        spin.append(mk.cylinder(f"clamp{i}", (ax, y, az), 0.066, 0.03, m, "steel", axis="Y",
                                segments=18))
    spin.append(ring_y("muzzle", 0.535, 0.068, 0.058, 0.04, m, "chrome", ax, az, 18))
    spin.append(mk.box("stripe", (ax, 0.42, az + 0.066), (0.02, 0.032, 0.006), m, "paint_yellow",
                       0.0))  # makes the spin readable
    return p, spin, GATLING_AXIS


def machine_gun(m):
    """Front-right pintle heavy machine gun with an armour shield, belt and ammo can."""
    p = [plate("foot", (0.0, -0.04, -0.06), (0.16, 0.24, 0.12), m, "gunmetal"),
         plate("base", (0.0, -0.04, 0.016), (0.2, 0.28, 0.032), m),
         mk.cylinder("pintle", (0.0, -0.04, 0.08), 0.026, 0.1, m, "steel", axis="Z", segments=12),
         mk.box("cradle", (0.0, -0.04, 0.135), (0.1, 0.12, 0.03), m, "olive", 0.006)]
    p += bolts("bolt", [(sx * 0.07, -0.04 + sy * 0.11) for sx in (-1, 1) for sy in (-1, 1)], m,
               z=0.032)
    z = 0.19
    p.append(mk.box("receiver", (0.0, -0.04, z), (0.08, 0.28, 0.08), m, "gunmetal", 0.01))
    p.append(mk.box("cover", (0.0, -0.02, z + 0.046), (0.07, 0.16, 0.014), m, "steel", 0.003))
    for sx in (-1, 1):  # spade grips + rear plate
        p.append(mk.tube(f"grip{sx}", (sx * 0.03, -0.18, z), (sx * 0.03, -0.24, z - 0.02), 0.011,
                         m, "trim_black", 8))
    p.append(mk.box("backplate", (0.0, -0.185, z), (0.09, 0.012, 0.07), m, "gunmetal", 0.003))
    jacket = [(0.0, 0.1), (0.028, 0.1)]
    for k in range(5):
        y = 0.11 + k * 0.04
        jacket += [(0.028, y), (0.023, y + 0.008), (0.023, y + 0.03), (0.028, y + 0.038)]
    jacket += [(0.028, 0.31), (0.0, 0.31)]
    p.append(mk.lathe("jacket", jacket, 14, m, "gunmetal", axis="Y", center=(0.0, 0.0, z)))
    p.append(mk.cylinder("barrel", (0.0, 0.43, z), 0.013, 0.24, m, "steel", axis="Y", segments=10))
    hider = [(0.0, 0.54), (0.022, 0.54), (0.026, 0.6), (0.016, 0.6), (0.0, 0.59)]
    p.append(mk.lathe("hider", hider, 12, m, "trim_black", axis="Y", center=(0.0, 0.0, z)))
    p.append(mk.box("front_sight", (0.0, 0.5, z + 0.025), (0.006, 0.012, 0.03), m, "trim_black",
                    0.0))
    # Armour shield with a gun slot, hazard-striped top edge.
    for sx in (-1, 1):
        p.append(mk.box(f"shield{sx}", (sx * 0.065, 0.08, z + 0.01), (0.09, 0.014, 0.16), m,
                        "olive", 0.004, rot=(0.0, 0.0, math.radians(sx * -12))))
    p.append(mk.box("shield_low", (0.0, 0.08, z - 0.055), (0.05, 0.014, 0.03), m, "olive", 0.003))
    p += [mk.box(f"haz{i}", (-0.09 + i * 0.03, 0.072, z + 0.08), (0.03, 0.004, 0.018), m,
                 "paint_yellow" if i % 2 == 0 else "trim_black", 0.0) for i in range(7)]
    # Ammo can on the outboard (+X) side, brass belt into the receiver.
    p.append(mk.box("can", (0.1, -0.06, 0.12), (0.07, 0.15, 0.1), m, "olive", 0.01))
    p.append(mk.box("can_lid", (0.1, -0.06, 0.174), (0.074, 0.154, 0.01), m, "steel", 0.002))
    for i in range(5):
        t = i / 4.0
        p.append(mk.cylinder(f"round{i}", (0.09 - 0.05 * t, -0.04, 0.18 + 0.03 * math.sin(t * 3.1)),
                             0.008, 0.05, m, "brass", axis="Y", segments=6))
    return p


def _mine(name, x, y, z, m):
    """Classic anti-tank landmine (radius 0.1): olive-green domed disc, ribbed rim, carry
    handle and a red pressure-fuze dot in the middle."""
    prof = [(0.0, 0.0), (0.088, 0.0), (0.1, 0.01), (0.1, 0.03), (0.09, 0.038), (0.06, 0.05),
            (0.03, 0.055), (0.0, 0.056)]
    p = [mk.lathe(f"{name}_shell", prof, 24, m, "mine_green", axis="Z", center=(x, y, z))]
    for i, zz in enumerate((0.014, 0.026)):  # ribbed rim
        p.append(mk.cylinder(f"{name}_rib{i}", (x, y, z + zz), 0.103, 0.005, m, "trim_black",
                             axis="Z", segments=24))
    p.append(mk.cylinder(f"{name}_fuze", (x, y, z + 0.057), 0.028, 0.008, m, "mine_green",
                         axis="Z", segments=16))
    p.append(mk.cylinder(f"{name}_dot", (x, y, z + 0.062), 0.017, 0.006, m, "mine_red",
                         axis="Z", segments=16))
    p.append(mk.tube(f"{name}_handle", (x + 0.07, y - 0.03, z + 0.036), (x + 0.07, y + 0.03, z + 0.036),
                     0.006, m, "steel", 6))
    return p


def landmine(m):
    """A single dropped mine (scaled up in `generate.py`), base at z = 0."""
    return _mine("mine", 0.0, 0.0, 0.0, m)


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
    for sx in (-1, 1):  # tall red warning lamps so the dropper reads from the chase camera
        p.append(mk.cylinder(f"beacon_post{sx}", (sx * 0.27, 0.15, 0.17), 0.012, 0.14, m, "steel",
                             axis="Z", segments=8))
        p.append(mk.lathe(f"beacon{sx}", [(0.0, 0.0), (0.03, 0.0), (0.028, 0.04), (0.0, 0.055)], 12,
                          m, "mine_red", axis="Z", center=(sx * 0.27, 0.15, 0.24)))
    for sx in (-1, 1):  # rear warning lamps
        p.append(mk.cylinder(f"lamp{sx}", (sx * 0.24, -0.15, 0.05), 0.022, 0.03, m, "taillight",
                             axis="Y", segments=12))
    return p
