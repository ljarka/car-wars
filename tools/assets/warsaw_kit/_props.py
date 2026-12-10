"""Warsaw Bemowo props (T-033): basketball court + hoop, playground swings and slide, street
lamp, park bench. Original stylized designs, CC0. Blender Z-up, base at z = 0.
"""
import math

import _mesh_kit as mk
from _dims import COURT_L, COURT_W


def basketball_court(rng, mats):
    """Flat tartan court with white lines (no collision; hoops are separate pieces)."""
    p = [mk.box("surface", (0, 0, 0.03), (COURT_W + 2.0, COURT_L + 2.0, 0.06), mats, "court_red")]
    hw, hl, t, z = COURT_W / 2, COURT_L / 2, 0.08, 0.065
    for sx in (1.0, -1.0):
        p.append(mk.box("side", (sx * hw, 0, z), (t, COURT_L, 0.02), mats, "trim_white"))
    for sy in (1.0, -1.0):
        p.append(mk.box("end", (0, sy * hl, z), (COURT_W, t, 0.02), mats, "trim_white"))
        p.append(mk.box("key", (0, sy * (hl - 2.9), z), (4.9, t, 0.02), mats, "trim_white"))
        for sx in (1.0, -1.0):
            p.append(mk.box("key_side", (sx * 2.45, sy * (hl - 1.45), z), (t, 2.9, 0.02), mats,
                            "trim_white"))
    p.append(mk.box("mid", (0, 0, z), (COURT_W, t, 0.02), mats, "trim_white"))
    for i in range(16):                                            # centre circle
        a = i * math.tau / 16
        p.append(mk.box("circle", (1.8 * math.cos(a), 1.8 * math.sin(a), z), (0.72, t, 0.02),
                        mats, "trim_white", rot=(0.0, 0.0, a + math.pi / 2)))
    return p


def basketball_hoop(rng, mats):
    """Pole at the origin, arm to a backboard facing +Y, orange ring."""
    p = [mk.cylinder("pole", (0, 0, 1.6), 0.1, 3.2, mats, "steel", axis="Z", segments=10),
         mk.box("arm", (0, 0.6, 3.05), (0.12, 1.2, 0.12), mats, "steel"),
         mk.box("board", (0, 1.2, 3.35), (1.8, 0.06, 1.05), mats, "trim_white"),
         mk.box("square", (0, 1.24, 3.25), (0.6, 0.02, 0.45), mats, "paint_red"),
         mk.cylinder("ring", (0, 1.5, 3.05), 0.23, 0.03, mats, "paint_orange", axis="Z",
                     segments=14)]
    return p


def swing_set(rng, mats):
    """Two A-frames, top bar and two seats on chains (along X)."""
    p = []
    for x in (-1.8, 1.8):
        for sy in (1.0, -1.0):
            p.append(mk.tube("leg", (x, sy * 0.9, 0.0), (x, 0.0, 2.4), 0.05, mats, "paint_teal", 8))
    p.append(mk.tube("bar", (-1.9, 0, 2.4), (1.9, 0, 2.4), 0.06, mats, "paint_teal", 8))
    for x in (-0.8, 0.8):
        for dx in (-0.22, 0.22):
            p.append(mk.tube("chain", (x + dx, 0, 2.4), (x + dx, 0, 0.55), 0.015, mats, "steel", 4))
        p.append(mk.box("seat", (x, 0, 0.52), (0.55, 0.22, 0.05), mats, "paint_red"))
    return p


def slide(rng, mats):
    """Ladder up to a platform with a roof, slide down along +Y."""
    p = []
    for sx in (1.0, -1.0):
        for sy in (1.0, -1.0):
            p.append(mk.cylinder("post", (sx * 0.6, sy * 0.6, 1.2), 0.05, 2.4, mats, "paint_teal",
                                 axis="Z", segments=8))
        p.append(mk.tube("rail", (sx * 0.3, -1.7, 0.0), (sx * 0.3, -0.6, 1.4), 0.04, mats,
                         "paint_yellow", 8))
    p.append(mk.box("deck", (0, 0, 1.4), (1.3, 1.3, 0.08), mats, "wood"))
    p.append(mk.box("roof", (0, 0, 2.45), (1.5, 1.5, 0.1), mats, "paint_red"))
    for i in range(4):
        z = 0.3 + i * 0.3
        p.append(mk.box("rung", (0, -1.7 + (z / 1.4) * 1.1, z), (0.6, 0.06, 0.04), mats, "wood"))
    ang = math.atan2(1.4, 2.6)
    p.append(mk.box("chute", (0, 1.95, 0.72), (0.6, 2.95, 0.05), mats, "paint_yellow",
                    rot=(ang, 0.0, 0.0)))
    return p


def lamp_post(rng, mats):
    """6 m street lamp, arm and lit head toward +Y."""
    return [mk.cylinder("pole", (0, 0, 3.0), 0.09, 6.0, mats, "galv", axis="Z", segments=10),
            mk.box("arm", (0, 0.7, 5.95), (0.08, 1.4, 0.08), mats, "galv"),
            mk.box("head", (0, 1.4, 5.85), (0.35, 0.7, 0.14), mats, "galv"),
            mk.box("glow", (0, 1.4, 5.77), (0.28, 0.6, 0.03), mats, "lamp")]


def bench(rng, mats):
    """Park bench (no collision)."""
    p = [mk.box("seat", (0, 0, 0.45), (1.8, 0.45, 0.06), mats, "wood"),
         mk.box("back", (0, -0.22, 0.75), (1.8, 0.05, 0.4), mats, "wood")]
    for x in (-0.75, 0.75):
        p.append(mk.box("leg", (x, -0.05, 0.22), (0.08, 0.45, 0.44), mats, "steel"))
    return p
