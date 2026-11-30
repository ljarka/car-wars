"""Roadside set pieces (look round 2): a 1970s gas station and a sunset billboard. Original
designs, no real brands or text. Real-world metres, Blender Z-up, front faces -Y.
"""
import math

import _mesh_kit as mk


def billboard(rnd, mats, width=9.0, height=3.6, lift=4.2):
    parts = []
    for x in (-width * 0.3, width * 0.3):
        parts.append(mk.box("leg", (x, 0.3, lift / 2 + 0.5), (0.3, 0.3, lift + 1.0), mats, "wood"))
        parts.append(mk.tube("brace", (x, 0.3, 0.2), (x * 0.3, 0.3, lift - 0.3), 0.07, mats,
                             "wood_grey", 6))
    parts.append(mk.box("back", (0, 0.12, lift + height / 2), (width + 0.3, 0.12, height + 0.3),
                        mats, "wood_grey", 0.02))
    # Face: retro sunset stripes with a half sun, framed in cream.
    bands = ["paint_yellow", "paint_orange", "paint_red", "paint_teal"]
    bh = height / len(bands)
    for i, mat in enumerate(bands):
        parts.append(mk.box("band", (0, 0.04, lift + height - bh * (i + 0.5)), (width, 0.04, bh),
                            mats, mat))
    sun = mk.cylinder("sun", (-width * 0.22, -0.0, lift + height * 0.42), height * 0.34, 0.05,
                      mats, "paint_cream", "Y", 28)
    parts.append(sun)
    for i in range(4):
        parts.append(mk.box("slit", (-width * 0.22, -0.035, lift + height * 0.30 - i * 0.22),
                            (height * 0.75, 0.02, 0.07), mats, "paint_red"))
    parts.append(mk.box("frame_t", (0, -0.02, lift + height + 0.08), (width + 0.3, 0.1, 0.16),
                        mats, "paint_cream"))
    parts.append(mk.box("frame_b", (0, -0.02, lift - 0.08), (width + 0.3, 0.1, 0.16), mats,
                        "paint_cream"))
    parts.append(mk.box("catwalk", (0, -0.5, lift - 0.25), (width, 0.8, 0.06), mats, "galv"))
    for x in (-width * 0.35, 0.0, width * 0.35):
        parts.append(mk.tube("lamp_arm", (x, -0.2, lift - 0.2), (x, -1.0, lift - 0.5), 0.03,
                             mats, "galv", 5))
        parts.append(mk.box("lamp", (x, -1.0, lift - 0.55), (0.35, 0.18, 0.1), mats, "lamp"))
    return parts


def pump(mats, x, y):
    return [
        mk.box("island", (x, y, 0.1), (0.9, 2.4, 0.2), mats, "concrete", 0.03),
        mk.box("pump", (x, y, 0.95), (0.55, 0.42, 1.5), mats, "paint_red", 0.06),
        mk.box("pump_top", (x, y, 1.78), (0.6, 0.46, 0.2), mats, "paint_cream", 0.06),
        mk.box("pump_face", (x, y - 0.215, 1.15), (0.34, 0.02, 0.4), mats, "glass", 0.01),
        mk.tube("hose", (x + 0.28, y, 1.3), (x + 0.33, y - 0.2, 0.55), 0.03, mats, "trim_black",
                6),
    ]


def gas_station(rnd, mats):
    parts = []
    # Forecourt slab.
    parts.append(mk.box("slab", (0, 0, 0.05), (22.0, 16.0, 0.1), mats, "concrete", 0.05))
    # Office + garage: cream walls, teal trim, flat roof with overhang.
    bx, by = 5.0, 4.0
    parts.append(mk.box("office", (bx, by, 1.8), (10.0, 6.0, 3.6), mats, "paint_cream", 0.06))
    parts.append(mk.box("roof", (bx, by, 3.75), (10.8, 6.8, 0.3), mats, "paint_teal", 0.05))
    parts.append(mk.box("trim", (bx, by - 3.01, 3.1), (10.0, 0.04, 0.35), mats, "paint_red"))
    parts.append(mk.box("window", (bx - 2.6, by - 3.02, 1.7), (3.4, 0.04, 1.6), mats, "glass",
                        0.02))
    parts.append(mk.box("door", (bx - 0.2, by - 3.02, 1.2), (1.0, 0.04, 2.3), mats, "glass", 0.02))
    parts.append(mk.box("garage", (bx + 2.9, by - 3.02, 1.4), (3.0, 0.06, 2.8), mats, "galv", 0.02))
    for k in range(7):
        parts.append(mk.box("garage_rib", (bx + 2.9, by - 3.06, 0.2 + k * 0.4), (3.0, 0.03, 0.04),
                            mats, "trim_black"))
    # Canopy on four posts over two pump islands.
    cx, cy = -4.0, -3.0
    for px in (cx - 3.5, cx + 3.5):
        for py in (cy - 2.0, cy + 2.0):
            parts.append(mk.box("canopy_post", (px, py, 2.4), (0.3, 0.3, 4.8), mats, "paint_cream",
                                0.03))
    parts.append(mk.box("canopy", (cx, cy, 5.0), (10.0, 6.5, 0.45), mats, "paint_teal", 0.06))
    parts.append(mk.box("canopy_band", (cx, cy - 3.26, 5.0), (10.0, 0.04, 0.3), mats, "paint_red"))
    parts.append(mk.box("canopy_light", (cx, cy, 4.76), (8.0, 4.5, 0.03), mats, "lamp"))
    for px in (cx - 1.6, cx + 1.6):
        parts += pump(mats, px, cy)
    # Pole sign: round disc with rings, on a tall post.
    sx, sy = -10.0, -7.0
    parts.append(mk.cylinder("sign_post", (sx, sy, 4.5), 0.18, 9.0, mats, "galv", "Z", 10))
    parts.append(mk.cylinder("sign_disc", (sx, sy, 9.6), 1.6, 0.25, mats, "paint_cream", "Y", 32,
                             0.03))
    parts.append(mk.cylinder("sign_ring", (sx, sy - 0.14, 9.6), 1.35, 0.04, mats, "paint_red",
                             "Y", 32))
    parts.append(mk.cylinder("sign_core", (sx, sy - 0.17, 9.6), 0.9, 0.04, mats, "paint_teal", "Y",
                             32))
    parts.append(mk.box("sign_bar", (sx, sy - 0.2, 9.6), (3.4, 0.04, 0.42), mats, "neon"))
    # Clutter: oil drums, tyre stack, an old sign board.
    for i in range(5):
        a = rnd.uniform(0, 2 * math.pi)
        parts.append(mk.cylinder("drum", (bx + 4.5 + math.cos(a) * 0.9, by + 3.6 + math.sin(a) * 0.6,
                                          0.45), 0.3, 0.9, mats, rnd.choice(["rust", "paint_red",
                                                                              "paint_teal"]),
                                 "Z", 12, 0.02))
    for k in range(4):
        parts.append(mk.lathe("tyre", [(0.22, -0.12), (0.36, -0.12), (0.38, 0.0), (0.36, 0.12),
                                       (0.22, 0.12)], 14, mats, "rubber", axis="Z",
                              center=(bx - 5.5, by + 3.6, 0.13 + k * 0.25)))
    return parts
