"""Roadside set piece (look round 2): a sunset billboard (the gas station is `_station.py`). Original
designs, no real brands or text. Real-world metres, Blender Z-up, front faces -Y.
"""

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
