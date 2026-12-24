"""Frost Pass train (T-058): steam engine with a snow plough and tender, three freight wagons, one
spoked driving wheel. Front is +Y (Godot -Z), rails at Z = 0.13. Origin: tip of the plough for the
engine, front coupling for a wagon (9 m pitch), hub for the wheel. Must stay below 4.3 m.
"""
import math

import _mesh_kit as mk

RAIL = 0.13
WHEEL_R = 0.72


def _wheels(p, ys, r, mats):
    for y in ys:
        for sx in (-1, 1):
            p.append(mk.cylinder("wheel", (sx * 0.8, y, RAIL + r), r, 0.14, mats, "steel", "X", 14))
            p.append(mk.cylinder("tyre", (sx * 0.89, y, RAIL + r), r * 0.72, 0.03, mats, "paint_red",
                                 "X", 12))


def _bogie(p, y, mats):
    _wheels(p, (y - 0.85, y + 0.85), 0.42, mats)
    for sx in (-1, 1):
        p.append(mk.box("bogie", (sx * 1.0, y, 0.62), (0.12, 2.3, 0.3), mats, "trim_black", 0.03))


def _plough(mats):
    """Pointed blade, 1.45 m half width, tip at the origin; slightly dished."""
    rings = []
    for z, back, wide in ((0.16, 0.0, 1.0), (0.75, 0.22, 0.95), (1.35, 0.18, 1.0), (1.75, 0.0, 1.02)):
        ring = [(x * wide, -abs(x) * 1.12 - back, z) for x in (-1.42, -0.95, -0.45, 0.0, 0.45, 0.95, 1.42)]
        rings.append(ring + [(1.42 * wide, -1.95, z), (-1.42 * wide, -1.95, z)])
    return mk.loft("plough", rings, mats, "paint_red")


def locomotive(rnd, mats):
    p = [_plough(mats)]
    for sx in (-1, 1):                                        # white edge and packed snow
        p.append(mk.tube("edge", (0, -0.02, 1.77), (sx * 1.47, -1.6, 1.77), 0.045, mats, "trim_white", 6))
    p.append(mk.box("beam", (0, -1.85, 1.15), (2.6, 0.22, 0.55), mats, "paint_red", 0.03))
    p.append(mk.box("frame", (0, -5.9, 0.98), (1.5, 8.2, 0.42), mats, "trim_black", 0.03))
    # Boiler, smokebox, fittings.
    zb = 2.28
    p.append(mk.cylinder("smokebox", (0, -2.75, zb), 0.90, 1.5, mats, "trim_black", "Y", 24, 0.04))
    p.append(mk.cylinder("door", (0, -1.98, zb), 0.66, 0.1, mats, "rim_dark", "Y", 24, 0.03))
    p.append(mk.cylinder("dart", (0, -1.90, zb), 0.10, 0.12, mats, "brass_paint", "Y", 10))
    p.append(mk.cylinder("boiler", (0, -5.35, zb), 0.86, 3.9, mats, "loco_green", "Y", 24))
    for y in (-3.6, -4.8, -6.0, -7.1):
        p.append(mk.cylinder("band", (0, y, zb), 0.885, 0.09, mats, "brass_paint", "Y", 24))
    p.append(mk.lathe("chimney", [(0.0, 0.0), (0.34, 0.0), (0.26, 0.16), (0.25, 0.74), (0.36, 0.86),
                                  (0.36, 0.98), (0.26, 0.98), (0.24, 0.5)], 18, mats, "trim_black", "Z",
                      (0, -2.7, zb + 0.82)))
    for y, r, m in ((-4.2, 0.36, "brass_paint"), (-5.5, 0.40, "loco_green")):
        p.append(mk.lathe("dome", [(r * 1.12, -0.12), (r, 0.1), (r * 0.97, 0.42), (r * 0.7, 0.62), (0.0, 0.70)],
                          18, mats, m, "Z", (0, y, zb + 0.80)))
    p.append(mk.box("boiler_snow", (0, -4.86, zb + 0.87), (0.62, 0.5, 0.10), mats, "snow", 0.04))
    p.append(mk.cylinder("lamp_ring", (0, -2.02, 3.32), 0.27, 0.34, mats, "brass_paint", "Y", 16))
    p.append(mk.cylinder("lamp", (0, -1.84, 3.32), 0.22, 0.04, mats, "headlight", "Y", 16))
    for sx in (-1, 1):
        p.append(mk.cylinder("side_lamp", (sx * 0.95, -1.70, 1.62), 0.14, 0.1, mats, "headlight", "Y", 12))
        p.append(mk.box("board", (sx * 1.12, -5.2, 1.62), (0.52, 6.2, 0.08), mats, "trim_black"))
        p.append(mk.box("board_edge", (sx * 1.38, -5.2, 1.60), (0.05, 6.2, 0.16), mats, "paint_red"))
        p.append(mk.cylinder("cylinder", (sx * 1.10, -3.0, 0.92), 0.34, 1.15, mats, "loco_green", "Y", 16, 0.03))
        p.append(mk.cylinder("cyl_end", (sx * 1.10, -2.4, 0.92), 0.24, 0.1, mats, "brass_paint", "Y", 14))
        p.append(mk.tube("handrail", (sx * 0.92, -2.2, zb + 0.35), (sx * 0.92, -7.3, zb + 0.35), 0.03, mats,
                         "galv", 6))
        p.append(mk.tube("pipe", (sx * 0.80, -2.9, zb - 0.45), (sx * 1.10, -3.0, 1.2), 0.09, mats, "steel", 8))
        p.append(mk.box("tank", (sx * 1.05, -6.3, 1.95), (0.42, 1.5, 0.5), mats, "trim_black", 0.12))
    _wheels(p, (-2.55, -3.45), 0.40, mats)
    # Cab.
    p.append(mk.box("cab", (0, -8.35, 1.78), (2.7, 1.9, 1.5), mats, "loco_green", 0.03))
    for sx in (-1, 1):
        for y in (-7.47, -8.4, -9.24):
            p.append(mk.box("pillar", (sx * 1.28, y, 3.0), (0.12, 0.14, 1.05), mats, "loco_green"))
        p.append(mk.box("cab_line", (sx * 1.36, -8.35, 2.30), (0.03, 1.8, 0.07), mats, "brass_paint"))
        p.append(mk.box("window", (sx * 0.72, -7.44, 3.0), (0.75, 0.05, 0.62), mats, "window_warm"))
    p.append(mk.box("cab_front", (0, -7.48, 3.0), (2.55, 0.08, 1.05), mats, "loco_green"))
    p.append(mk.box("cab_dark", (0, -8.6, 2.9), (2.3, 1.2, 1.0), mats, "trim_black"))
    p.append(_roof(-7.2, -9.65, 1.45, 3.45, 0.42, mats, "trim_black"))
    p.append(_roof(-7.3, -9.55, 1.32, 3.56, 0.44, mats, "snow"))
    # Tender.
    p.append(mk.box("t_frame", (0, -12.5, 0.98), (1.7, 5.3, 0.3), mats, "trim_black", 0.03))
    p.append(mk.box("t_body", (0, -12.5, 1.95), (2.7, 5.1, 1.65), mats, "loco_green", 0.05))
    for sx in (-1, 1):
        p.append(mk.box("t_line", (sx * 1.36, -12.5, 2.45), (0.03, 4.8, 0.08), mats, "brass_paint"))
        p.append(mk.box("t_line", (sx * 1.36, -12.5, 1.45), (0.03, 4.8, 0.08), mats, "brass_paint"))
    from _alpine_props import _lump
    p.append(_lump("coal", (0, -11.9, 2.72), (1.15, 1.7, 0.55), rnd, mats, "trim_black", 2, 0.22, 2.6))
    p.append(mk.box("t_snow", (0, -14.2, 2.82), (2.5, 1.5, 0.14), mats, "snow", 0.05))
    _bogie(p, -11.1, mats)
    _bogie(p, -13.9, mats)
    p.append(mk.box("coupler", (0, -9.75, 0.95), (0.3, 0.5, 0.2), mats, "steel"))
    return p


def _roof(y0, y1, half, z, rise, mats, mat):
    n = 10
    rings = []
    for y in (y0, y1):
        ring = [(half * math.cos(math.pi * k / n), y, z + rise * math.sin(math.pi * k / n)) for k in range(n + 1)]
        rings.append(ring + [(-half, y, z - 0.08), (half, y, z - 0.08)])
    return mk.loft("roof", rings, mats, mat)


def _underframe(mats):
    p = [mk.box("frame", (0, -4.5, 0.98), (2.3, 8.3, 0.26), mats, "trim_black", 0.03),
         mk.box("coupler", (0, -0.2, 0.95), (0.26, 0.5, 0.2), mats, "steel"),
         mk.box("coupler", (0, -8.8, 0.95), (0.26, 0.5, 0.2), mats, "steel")]
    _bogie(p, -2.1, mats)
    _bogie(p, -6.9, mats)
    return p


def wagon_box(rnd, mats):
    p = _underframe(mats)
    p.append(mk.box("body", (0, -4.5, 2.2), (2.6, 8.2, 2.2), mats, "barn_red", 0.02))
    for sx in (-1, 1):
        for k in range(9):
            p.append(mk.box("rib", (sx * 1.32, -0.55 - k * 0.9875, 2.2), (0.07, 0.10, 2.2), mats, "timber"))
        p.append(mk.box("door", (sx * 1.35, -4.5, 2.15), (0.08, 1.9, 1.95), mats, "paint_cream"))
        p.append(mk.tube("door_x", (sx * 1.41, -3.7, 1.35), (sx * 1.41, -5.3, 3.0), 0.05, mats, "barn_red", 4))
        p.append(mk.box("rail", (sx * 1.37, -4.5, 3.22), (0.08, 4.2, 0.1), mats, "steel"))
    p.append(_roof(-0.3, -8.7, 1.42, 3.32, 0.45, mats, "roof_tin"))
    p.append(_roof(-0.4, -8.6, 1.30, 3.44, 0.50, mats, "snow"))
    return p


def wagon_tank(rnd, mats):
    p = _underframe(mats)
    p.append(mk.lathe("tank", [(0.0, -8.4), (0.7, -8.3), (1.08, -7.95), (1.16, -7.6), (1.16, -1.4), (1.08, -1.05),
                               (0.7, -0.7), (0.0, -0.6)], 24, mats, "paint_cream", "Y", (0, 0, 2.30)))
    for y in (-2.0, -7.0):
        p.append(mk.cylinder("strap", (0, y, 2.30), 1.19, 0.12, mats, "trim_black", "Y", 24))
        p.append(mk.box("saddle", (0, y, 1.3), (2.1, 0.4, 0.6), mats, "trim_black"))
    p.append(mk.cylinder("stripe", (0, -4.5, 2.30), 1.175, 1.5, mats, "paint_yellow", "Y", 24))
    p.append(mk.cylinder("hatch", (0, -4.5, 3.55), 0.36, 0.35, mats, "trim_black", "Z", 14))
    for y in (-2.9, -6.1):
        p.append(mk.box("snow", (0, y, 3.45), (1.0, 2.0, 0.16), mats, "snow", 0.07))
    return p


def wagon_logs(rnd, mats):
    p = _underframe(mats)
    p.append(mk.box("deck", (0, -4.5, 1.16), (2.6, 8.2, 0.14), mats, "wood"))
    for sx in (-1, 1):
        for y in (-1.0, -3.2, -5.8, -8.0):
            p.append(mk.box("stake", (sx * 1.27, y, 2.1), (0.12, 0.14, 1.9), mats, "steel"))
    for row, count in enumerate((4, 3, 4)):
        for k in range(count):
            x = (k - (count - 1) / 2) * 0.60
            z = 1.52 + row * 0.54
            y = -4.5 + rnd.uniform(-0.18, 0.18)
            p.append(mk.cylinder("log", (x, y, z), 0.29, 7.6, mats, "bark", "Y", 10))
            p.append(mk.cylinder("cut", (x, y, z), 0.25, 7.64, mats, "log_cut", "Y", 10))
    p.append(mk.box("snow", (0, -4.5, 2.92), (2.0, 7.0, 0.16), mats, "snow", 0.07))
    return p


def train_wheel(rnd, mats):
    """Driving wheel, axis X, hub at the origin; seen from both sides."""
    p = [mk.lathe("rim", [(WHEEL_R, -0.07), (WHEEL_R, 0.07), (WHEEL_R - 0.12, 0.07), (WHEEL_R - 0.12, -0.07),
                          (WHEEL_R, -0.07)], 24, mats, "steel"),
         mk.cylinder("hub", (0, 0, 0), 0.17, 0.2, mats, "paint_red", "X", 12)]
    for k in range(10):
        a = math.tau * k / 10
        p.append(mk.box("spoke", (0, 0.38 * math.cos(a), 0.38 * math.sin(a)), (0.07, 0.48, 0.07), mats,
                        "paint_red", rot=(a, 0, 0)))
    p.append(mk.box("weight", (0, -0.42, 0), (0.09, 0.26, 0.62), mats, "paint_red"))
    p.append(mk.cylinder("pin", (0, 0.32, 0), 0.08, 0.34, mats, "galv", "X", 8))
    return p
