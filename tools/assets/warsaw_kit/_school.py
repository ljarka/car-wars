"""Primary school for Warsaw Bemowo (T-033, owner photos): red-brick ground floor with a glazed
entrance, two white floors with large windows, a blue corner accent, a sign on the street side,
and a flat roof deck with a blue sports court reached by a ramp along the park side. The ramp
and its landing are layout terrain; this piece adds their guard rails (visual). Original design,
CC0. Blender Z-up; +Y = Godot -Z (north, park side); centred on the origin.
"""
import bpy

import _mesh_kit as mk
from _dims import (FLOOR_H, PARAPET_H, RAIL_H, SCHOOL_FLOORS, SCHOOL_L, SCHOOL_LANDING_X1,
                   SCHOOL_RAMP_W, SCHOOL_RAMP_X0, SCHOOL_RAMP_X1, SCHOOL_ROOF, SCHOOL_W)


def _sign(text, x, y, z, size, mats, mat):
    bpy.ops.object.text_add(location=(x, y, z), rotation=(1.5708, 0.0, 0.0))
    obj = bpy.context.object
    obj.data.body = text
    obj.data.size = size
    obj.data.extrude = 0.04
    obj.data.align_x = "CENTER"
    bpy.ops.object.convert(target="MESH")
    obj.data.materials.clear()
    obj.data.materials.append(mats[mat])
    return obj


def school(rng, mats):
    hw, hl = SCHOOL_W / 2, SCHOOL_L / 2
    gf = FLOOR_H + 0.1
    p = [mk.box("ground_floor", (0, 0, gf / 2), (SCHOOL_W - 0.3, SCHOOL_L - 0.3, gf), mats,
                "brick_red"),
         mk.box("upper", (0, 0, gf + (SCHOOL_ROOF - gf) / 2), (SCHOOL_W, SCHOOL_L,
                                                              SCHOOL_ROOF - gf), mats,
                "facade_white"),
         mk.box("corner_blue", (-hw + 1.6, -hl - 0.02, gf + (SCHOOL_ROOF - gf) / 2),
                (1.2, 0.06, SCHOOL_ROOF - gf), mats, "balcony_blue")]
    for sy in (1.0, -1.0):
        y = sy * (hl + 0.03)
        for i in range(11):                                   # upper-floor windows
            x = -20.0 + i * 4.0
            for f in (1, 2):
                z = f * FLOOR_H + 1.55
                p.append(mk.box("frame", (x, y, z), (2.7, 0.05, 1.9), mats, "trim_white"))
                p.append(mk.box("window", (x, y + sy * 0.02, z), (2.5, 0.05, 1.7), mats,
                                "window_dark"))
        for i in range(9):                                    # ground floor
            x = -18.0 + i * 4.5
            if sy < 0 and abs(x) < 7.0:
                continue
            p.append(mk.box("gf_window", (x, sy * (hl - 0.12), 1.5), (2.8, 0.05, 2.0), mats,
                            "window_dark"))
    p.append(mk.box("lobby_glass", (0, -hl + 0.1, 1.5), (13.0, 0.06, 2.8), mats, "glass_rail"))
    # Main entrance under the sign: dark portal, two glazed double doors, frames and handles.
    ey = -hl - 0.04
    p.append(mk.box("portal", (0, ey, 1.35), (7.4, 0.06, 2.7), mats, "trim_black"))
    for dx in (-1.8, 1.8):
        for leaf in (-0.75, 0.75):
            x = dx + leaf
            p.append(mk.box("door_glass", (x, ey - 0.03, 1.2), (1.3, 0.04, 2.2), mats, "glass_rail"))
            p.append(mk.box("door_rail", (x, ey - 0.06, 1.0), (1.3, 0.04, 0.08), mats, "galv"))
            p.append(mk.box("handle", (x - leaf * 0.75, ey - 0.09, 1.15), (0.05, 0.06, 0.5), mats,
                            "galv"))
        p.append(mk.box("door_frame", (dx, ey - 0.05, 2.38), (3.2, 0.06, 0.12), mats, "galv"))
    p.append(mk.box("mullion", (0, ey - 0.05, 1.3), (0.3, 0.06, 2.6), mats, "brick_red"))
    p.append(mk.box("step", (0, -hl - 1.2, 0.08), (8.4, 2.4, 0.16), mats, "concrete"))
    p.append(mk.box("canopy", (0, -hl - 1.0, gf + 0.05), (14.0, 2.0, 0.2), mats, "facade_white"))
    p.append(_sign("SZKOŁA PODSTAWOWA", 0, -hl - 0.06, gf + 0.55, 1.15, mats, "balcony_blue"))
    # Roof deck: blue court with white lines, parapets (gap where the landing meets the roof).
    z = SCHOOL_ROOF + 0.03
    p.append(mk.box("court", (-8.0, 0, z), (20.0, 11.0, 0.05), mats, "sign_blue"))
    for sx in (1.0, -1.0):
        p.append(mk.box("court_side", (-8.0 + sx * 9.6, 0, z + 0.02), (0.1, 10.0, 0.02), mats,
                        "trim_white"))
    for sy in (1.0, -1.0):
        p.append(mk.box("court_end", (-8.0, sy * 5.0, z + 0.02), (19.2, 0.1, 0.02), mats,
                        "trim_white"))
    p.append(mk.box("court_mid", (-8.0, 0, z + 0.02), (0.1, 10.0, 0.02), mats, "trim_white"))
    top = SCHOOL_ROOF + PARAPET_H / 2
    for sx in (1.0, -1.0):
        p.append(mk.box("parapet_ew", (sx * (hw - 0.15), 0, top), (0.3, SCHOOL_L, PARAPET_H), mats,
                        "facade_white"))
    p.append(mk.box("parapet_s", (0, -(hl - 0.15), top), (SCHOOL_W, 0.3, PARAPET_H), mats,
                    "facade_white"))
    seg = SCHOOL_RAMP_X1 + hw
    p.append(mk.box("parapet_n", (-hw + seg / 2, hl - 0.15, top), (seg, 0.3, PARAPET_H), mats,
                    "facade_white"))
    p.append(mk.box("stair_house", (-19.5, 0, SCHOOL_ROOF + 1.5), (5.0, 6.0, 3.0), mats,
                    "facade_white"))
    # Guard rails on the outer edge of the ramp and the landing (collision: layout boxes).
    ry = hl + SCHOOL_RAMP_W - 0.1
    run = SCHOOL_RAMP_X1 - SCHOOL_RAMP_X0
    for i in range(10):
        x = SCHOOL_RAMP_X0 + run * i / 9
        zz = SCHOOL_ROOF * (x - SCHOOL_RAMP_X0) / run
        p.append(mk.box("rail_post", (x, ry, zz + RAIL_H / 2), (0.1, 0.1, RAIL_H), mats, "galv"))
    p.append(mk.tube("ramp_rail", (SCHOOL_RAMP_X0, ry, RAIL_H), (SCHOOL_RAMP_X1, ry,
                                                                 SCHOOL_ROOF + RAIL_H),
                     0.06, mats, "galv", 8))
    lz = SCHOOL_ROOF + RAIL_H
    p.append(mk.tube("landing_rail_n", (SCHOOL_RAMP_X1, ry, lz), (SCHOOL_LANDING_X1, ry, lz),
                     0.06, mats, "galv", 8))
    p.append(mk.tube("landing_rail_e", (SCHOOL_LANDING_X1 - 0.1, hl, lz),
                     (SCHOOL_LANDING_X1 - 0.1, ry, lz), 0.06, mats, "galv", 8))
    for x in (SCHOOL_RAMP_X1, (SCHOOL_RAMP_X1 + SCHOOL_LANDING_X1) / 2, SCHOOL_LANDING_X1 - 0.1):
        p.append(mk.box("landing_post", (x, ry, SCHOOL_ROOF + RAIL_H / 2), (0.1, 0.1, RAIL_H),
                        mats, "galv"))
    return p
