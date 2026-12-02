"""Trunk Sky Mortar (upright heavy tube on a trunnion turntable + shell rack), roof Homing Missile
launcher (twin missiles on a rail beam) and hood Rocket Salvo pod (2x3 tubes with rocket tips)."""
import math

import _mesh_kit as mk
from _parts import bolts, hazard_band, missile_y, plate, ring_y

MORTAR_TILT = math.radians(-4.0)  # near-vertical, muzzle leans slightly forward (+Y)


def _pose(parts, tilt_x, lift_z):
    """Bakes a sub-assembly built around the origin, then tilts it about X and lifts it."""
    mk.bake_transforms(parts)
    for o in parts:
        o.rotation_mode = "XYZ"
        o.rotation_euler = (tilt_x, 0.0, 0.0)
        o.location = (0.0, 0.0, lift_z)


def _shell(name, x, y, z, m):
    prof = [(0.0, 0.0), (0.03, 0.0), (0.03, 0.06), (0.034, 0.065), (0.034, 0.1)]
    tip = [(0.034, 0.1), (0.028, 0.125), (0.014, 0.145), (0.0, 0.152)]
    return [mk.lathe(f"{name}_case", prof + [(0.0, 0.1)], 12, m, "brass", axis="Z", center=(x, y, z)),
            mk.lathe(f"{name}_tip", tip, 12, m, "olive", axis="Z", center=(x, y, z))]


def sky_mortar(m):
    p = [mk.cylinder("foot", (0.0, 0.0, -0.06), 0.18, 0.12, m, "gunmetal", axis="Z", segments=20),
         mk.cylinder("turntable", (0.0, 0.0, 0.02), 0.2, 0.04, m, "steel", axis="Z", segments=28,
                     bevel_w=0.006),
         mk.cylinder("ring", (0.0, 0.0, 0.05), 0.17, 0.02, m, "trim_black", axis="Z", segments=28)]
    p += bolts("bolt", [(0.18 * math.cos(math.radians(a)), 0.18 * math.sin(math.radians(a)))
                        for a in range(0, 360, 45)], m, z=0.04, radius=0.012)
    for sx in (-1, 1):  # trunnion yoke
        p.append(mk.box(f"yoke{sx}", (sx * 0.13, 0.0, 0.14), (0.035, 0.17, 0.2), m, "olive", 0.012))
        p.append(mk.cylinder(f"pin{sx}", (sx * 0.155, 0.0, 0.22), 0.035, 0.03, m, "chrome",
                             axis="X", segments=14))
    tube = [(0.0, -0.13), (0.07, -0.15), (0.095, -0.11), (0.095, 0.38), (0.112, 0.395),
            (0.112, 0.43), (0.072, 0.43), (0.072, 0.33), (0.0, 0.33)]
    barrel = [mk.lathe("tube", tube, 24, m, "olive", axis="Z", center=(0.0, 0.0, 0.0))]
    for i, z in enumerate((0.02, 0.15, 0.27)):  # reinforcing hoops
        barrel.append(mk.cylinder(f"hoop{i}", (0.0, 0.0, z), 0.103, 0.025, m, "gunmetal",
                                  axis="Z", segments=24))
    barrel.append(mk.cylinder("trunnion", (0.0, 0.0, 0.0), 0.04, 0.24, m, "gunmetal", axis="X",
                              segments=14))
    _pose(barrel, MORTAR_TILT, 0.22)  # tilt about the trunnion axis, lift onto the yoke
    p += barrel
    # Hydraulic recoil struts from the turntable to the tube's rear.
    for sx in (-1, 1):
        p.append(mk.tube(f"strut{sx}", (sx * 0.07, -0.14, 0.06), (sx * 0.06, -0.06, 0.18), 0.018, m,
                         "chrome", 10))
        p.append(mk.tube(f"sleeve{sx}", (sx * 0.07, -0.14, 0.06), (sx * 0.066, -0.1, 0.12), 0.026,
                         m, "trim_black", 10))
    # Elevation hand-wheel on the right cheek.
    p.append(mk.cylinder("wheel", (0.175, 0.0, 0.12), 0.05, 0.012, m, "steel", axis="X",
                         segments=16))
    p.append(mk.cylinder("hub", (0.18, 0.0, 0.12), 0.014, 0.03, m, "chrome", axis="X", segments=8))
    # Ready rack with two shells behind the tube.
    p.append(mk.box("rack", (0.0, -0.2, 0.05), (0.2, 0.08, 0.04), m, "gunmetal", 0.006))
    for i, x in enumerate((-0.05, 0.05)):
        p += _shell(f"shell{i}", x, -0.2, 0.07, m)
    return p


def homing_missile(m):
    p = [mk.cylinder("foot", (0.0, 0.0, -0.06), 0.13, 0.12, m, "gunmetal", axis="Z", segments=20),
         mk.cylinder("swivel", (0.0, 0.0, 0.02), 0.14, 0.04, m, "steel", axis="Z", segments=24,
                     bevel_w=0.005),
         mk.box("pedestal", (0.0, 0.0, 0.085), (0.1, 0.14, 0.1), m, "gunmetal", 0.012)]
    p += bolts("bolt", [(0.12 * math.cos(math.radians(a)), 0.12 * math.sin(math.radians(a)))
                        for a in range(45, 360, 90)], m, z=0.04, radius=0.012)
    p.append(mk.box("beam", (0.0, 0.0, 0.15), (0.44, 0.46, 0.04), m, "olive", 0.01))
    p.append(mk.box("spine", (0.0, 0.0, 0.18), (0.06, 0.5, 0.03), m, "gunmetal", 0.006))
    p += hazard_band("haz", -0.21, 0.21, -0.234, 0.135, 0.165, m, n=8)
    extras = {}
    slots = [(-0.15, 0.26, "ammo_1"), (0.15, 0.26, "ammo_2"), (0.0, 0.31, "ammo_3")]
    for x, mz, key in slots:
        for y in (-0.1, 0.12):  # hanger pylons
            p.append(mk.box(f"pylon_{key}_{y}", (x, y, mz - 0.07), (0.02, 0.05, 0.05), m, "trim_black",
                            0.004))
        extras[key] = missile_y(f"msl_{key}", x, 0.02, mz, 0.62, 0.048, m)
    # Seeker / guidance radar dome on the front of the beam.
    dome = [(0.0, 0.0), (0.045, 0.0), (0.042, 0.02), (0.028, 0.038), (0.0, 0.046)]
    p.append(mk.lathe("radar", dome, 16, m, "glass", axis="Y", center=(0.0, 0.235, 0.19)))
    p.append(mk.cylinder("radar_base", (0.0, 0.225, 0.19), 0.047, 0.02, m, "chrome", axis="Y",
                         segments=16))
    p.append(mk.box("blast_shield", (0.0, -0.25, 0.2), (0.42, 0.012, 0.07), m, "steel", 0.003,
                    rot=(math.radians(20), 0.0, 0.0)))
    return {"pod": p, "extras": extras}


def rocket_salvo(m):
    p = [plate("foot", (0.0, -0.04, -0.035), (0.20, 0.22, 0.07), m, "gunmetal"),
         plate("base", (0.0, -0.04, 0.014), (0.24, 0.26, 0.028), m),
         # Armoured elevation riser pedestal + twin hydraulic struts so the 6-tube pod clears hood specials.
         mk.box("riser_post", (0.0, -0.06, 0.175), (0.14, 0.14, 0.29), m, "gunmetal", 0.012),
         mk.box("riser_brace", (0.0, -0.14, 0.125), (0.10, 0.07, 0.19), m, "steel", 0.008,
                rot=(math.radians(22), 0.0, 0.0)),
         mk.box("hinge_block", (0.0, -0.04, 0.31), (0.16, 0.14, 0.07), m, "gunmetal", 0.01),
         mk.cylinder("hinge", (0.0, -0.04, 0.32), 0.03, 0.24, m, "chrome", axis="X", segments=12)]
    for sx in (-1, 1):
        p.append(mk.tube(f"lift_strut{sx}", (sx * 0.09, 0.06, 0.03), (sx * 0.11, 0.08, 0.32),
                         0.016, m, "chrome", 10))
        p.append(mk.tube(f"lift_sleeve{sx}", (sx * 0.09, 0.06, 0.03), (sx * 0.10, 0.07, 0.18),
                         0.024, m, "trim_black", 10))
    p += bolts("bolt", [(sx * 0.11, -0.04 + sy * 0.12) for sx in (-1, 1) for sy in (-1, 1)], m,
               z=0.032)
    # Launcher box, tilted up 6 degrees, open tubes on the front face.
    pod = [mk.box("pod", (0.0, 0.0, 0.0), (0.4, 0.42, 0.2), m, "olive", 0.022)]
    for sx in (-1, 1):  # armoured cheeks + stripe
        pod.append(mk.box(f"cheek{sx}", (sx * 0.208, 0.0, 0.0), (0.02, 0.36, 0.17), m, "gunmetal",
                          0.006))
    pod.append(mk.box("stripe", (0.0, 0.0, 0.101), (0.4, 0.06, 0.004), m, "warhead", 0.0))
    for row, z in enumerate((-0.045, 0.045)):
        for col, x in enumerate((-0.12, 0.0, 0.12)):
            n = f"t{row}{col}"
            pod.append(ring_y(f"{n}_rim", 0.215, 0.05, 0.038, 0.03, m, "steel", x, z, 16))
            pod.append(mk.cylinder(f"{n}_bore", (x, 0.205, z), 0.039, 0.012, m, "trim_black",
                                   axis="Y", segments=16))
            tip = [(0.034, 0.0), (0.03, 0.02), (0.016, 0.04), (0.0, 0.05)]
            pod.append(mk.lathe(f"{n}_tip", tip, 12, m, "warhead", axis="Y", center=(x, 0.21, z)))
    for row, z in enumerate((-0.045, 0.045)):  # rear: exhaust nozzles behind each tube
        for col, x in enumerate((-0.12, 0.0, 0.12)):
            pod.append(ring_y(f"n{row}{col}", -0.215, 0.044, 0.03, 0.03, m, "steel", x, z, 14))
            pod.append(mk.cylinder(f"n{row}{col}_soot", (x, -0.206, z), 0.031, 0.01, m,
                                   "trim_black", axis="Y", segments=14))
    pod.append(mk.box("rear_band", (0.0, -0.212, 0.088), (0.4, 0.006, 0.02), m, "paint_yellow",
                      0.0))
    pod.append(mk.tube("handle", (-0.1, -0.08, 0.11), (0.1, -0.08, 0.11), 0.01, m, "chrome", 8))
    pod.append(mk.cylinder("antenna", (0.15, -0.15, 0.17), 0.005, 0.14, m, "trim_black",
                           axis="Z", segments=6))
    _pose(pod, math.radians(6.0), 0.42)
    p += pod
    return p
