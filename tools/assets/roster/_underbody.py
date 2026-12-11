"""What you see when a car rolls over or flies off a ramp (T-043): ladder frame rails and
cross-members, stamped floor ribs, the drivetrain (oil pan, gearbox, drive shaft, differential),
an exhaust run with a muffler into each tailpipe, and a fuel tank. Placed from the body envelope
(`stations` floor height, axles, wheel-well walls), inboard of the suspension arms.

Blender space: front -Y, left +X, up +Z; the ground is z = 0.
"""
import _mesh_kit as mk
from _exhaust import EXHAUST_SPECS

# car_id -> layout: "front" engine + drive shaft (muscle, trucks) or "rear" engine (buggy).
LAYOUT = {"prototype": "front", "interceptor": "front", "bruiser": "front", "crusher": "front",
          "viper": "rear"}


def _floor_z(spec, y):
    """Floor (tub bottom) height at `y`, linear between stations."""
    st = spec["stations"]
    if y <= st[0][0]:
        return st[0][2]
    for a, b in zip(st, st[1:]):
        if a[0] <= y <= b[0]:
            t = (y - a[0]) / max(b[0] - a[0], 1e-6)
            return a[2] + (b[2] - a[2]) * t
    return st[-1][2]


def build_underbody(car_id, spec, mats):
    fy, ry = spec["front_axle_y"], spec["rear_axle_y"]
    y_lo = spec["stations"][0][0] + 0.12
    y_hi = spec["stations"][-1][0] - 0.12
    zf = min(st[2] for st in spec["stations"][1:-1])  # flat floor between the overhangs
    rail_x = min(0.30, spec.get("arch_inner_x", 0.36) - 0.10)
    if car_id == "viper":
        rail_x = 0.22
    rz = zf - 0.045
    p = []
    # Ladder frame: two rails, cross-members at both axles, mid-floor and both ends.
    for sx in (1.0, -1.0):
        p.append(mk.box("frame_rail", (sx * rail_x, (y_lo + y_hi) / 2, rz),
                        (0.07, y_hi - y_lo, 0.075), mats, "underbody", 0.01))
    for y in (y_lo + 0.05, fy + 0.30, (fy + ry) / 2, ry - 0.30, y_hi - 0.05):
        p.append(mk.box("cross_member", (0.0, y, rz + 0.005), (2 * rail_x + 0.04, 0.06, 0.05),
                        mats, "underbody", 0.008))
    # Stamped floor-pan ribs between the axles.
    y = fy + 0.42
    while y < ry - 0.42:
        p.append(mk.box("floor_rib", (0.0, y, _floor_z(spec, y) - 0.008),
                        (2 * rail_x - 0.10, 0.035, 0.016), mats, "underbody", 0.0))
        y += 0.16
    if LAYOUT.get(car_id) == "front":
        p += _front_engine_drivetrain(spec, mats, zf, rz)
    else:
        p += _rear_engine_drivetrain(spec, mats, zf)
    p += _exhaust_run(car_id, spec, mats, zf)
    # Fuel tank behind the rear axle (strapped between the rails).
    tank_y = min(ry + 0.30, y_hi - 0.16)
    p.append(mk.box("fuel_tank", (0.0, tank_y, rz + 0.01), (2 * rail_x - 0.10, 0.26, 0.11), mats,
                    "rim_dark", 0.025))
    for dy in (-0.08, 0.08):
        p.append(mk.box("tank_strap", (0.0, tank_y + dy, rz - 0.047), (2 * rail_x - 0.06, 0.03,
                        0.012), mats, "steel", 0.0))
    return p


def _front_engine_drivetrain(spec, mats, zf, rz):
    fy, ry, wz = spec["front_axle_y"], spec["rear_axle_y"], spec["wheel_z"]
    p = [mk.box("oil_pan", (0.0, fy + 0.08, zf - 0.06), (0.30, 0.42, 0.09), mats, "gunmetal", 0.02),
         mk.box("engine_block", (0.0, fy + 0.10, zf - 0.005), (0.40, 0.56, 0.04), mats, "gunmetal",
                0.01)]
    for k in range(4):  # cooling fins on the pan
        p.append(mk.box("pan_fin", (0.0, fy - 0.08 + k * 0.10, zf - 0.108), (0.24, 0.012, 0.012),
                        mats, "gunmetal", 0.0))
    g0, g1 = (0.0, fy + 0.36, zf - 0.04), (0.0, fy + 0.86, zf - 0.035)
    p.append(mk.tube("gearbox", g0, g1, 0.085, mats, "gunmetal", 12))
    p.append(mk.tube("gearbox_tail", g1, (0.0, fy + 1.0, zf - 0.035), 0.05, mats, "gunmetal", 10))
    diff_z = min(wz, zf - 0.02)
    p.append(mk.tube("drive_shaft", (0.0, fy + 1.0, zf - 0.035), (0.0, ry - 0.12, diff_z), 0.032,
                     mats, "steel", 10))
    p.append(mk.cylinder("u_joint", (0.0, ry - 0.14, diff_z), 0.045, 0.05, mats, "steel", "Y", 10))
    p.append(mk.box("differential", (0.0, ry, diff_z), (0.22, 0.20, 0.20), mats, "gunmetal", 0.06))
    p.append(mk.cylinder("diff_cover", (0.0, ry + 0.11, diff_z), 0.09, 0.03, mats, "steel", "Y", 14))
    return p


def _rear_engine_drivetrain(spec, mats, zf):
    fy, ry, wz = spec["front_axle_y"], spec["rear_axle_y"], spec["wheel_z"]
    p = [mk.box("skid_plate", (0.0, fy - 0.10, zf - 0.03), (0.58, 0.60, 0.02), mats, "steel", 0.01),
         mk.box("transaxle", (0.0, ry - 0.06, wz + 0.02), (0.36, 0.32, 0.22), mats, "gunmetal",
                0.05),
         mk.box("sump", (0.0, ry + 0.28, zf - 0.02), (0.30, 0.26, 0.08), mats, "gunmetal", 0.02)]
    for k in range(3):
        p.append(mk.box("skid_rib", (0.0, fy - 0.30 + k * 0.20, zf - 0.045), (0.52, 0.03, 0.012),
                        mats, "steel", 0.0))
    return p


def _exhaust_run(car_id, spec, mats, zf):
    ex = EXHAUST_SPECS.get(car_id)
    if ex is None:
        return []
    xo, y0, _y1, z0, _z1, rad, _tip = ex
    fy, ry = spec["front_axle_y"], spec["rear_axle_y"]
    pz = zf - 0.05
    p = []
    for sx in (1.0, -1.0):
        if LAYOUT.get(car_id) == "front":
            header = (sx * 0.16, fy + 0.10, zf - 0.02)
            mid = (sx * 0.16, fy + 0.60, pz)
        else:  # rear engine: short run from the engine straight back
            header = (sx * 0.12, ry + 0.05, zf + 0.04)
            mid = (sx * 0.16, ry + 0.20, pz)
        muffler_y0 = max(mid[1] + 0.10, ry - 0.62) if LAYOUT.get(car_id) == "front" else mid[1]
        muffler = (sx * 0.20, muffler_y0 + 0.22, pz)
        p.append(mk.tube("exhaust_pipe", header, mid, rad * 0.8, mats, "steel", 10))
        if LAYOUT.get(car_id) == "front":
            p.append(mk.tube("exhaust_pipe", mid, (sx * 0.20, muffler_y0, pz), rad * 0.8, mats,
                             "steel", 10))
            p.append(mk.box("muffler", muffler, (0.16, 0.44, 0.10), mats, "steel", 0.04))
            p.append(mk.tube("exhaust_pipe", (sx * 0.20, muffler_y0 + 0.44, pz),
                             (sx * xo, y0, z0), rad * 0.8, mats, "steel", 10))
        else:
            p.append(mk.tube("exhaust_pipe", mid, (sx * xo, y0, z0), rad * 0.8, mats, "steel", 10))
    return p
