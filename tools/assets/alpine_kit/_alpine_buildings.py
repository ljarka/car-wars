"""Frost Pass buildings (T-057): chalet, railway station, tunnel portal, bridge over the track.
Colliders: one box each in `ArenaDecor.SCENERY_COLLIDERS`; the bridge's are in `layout.json`.
"""
import math

import bmesh

import _mesh_kit as mk

BRIDGE_TOP = 5.0          # deck height; the T-058 train must stay below 4.3 m
BRIDGE_HALF = 5.0         # half length along Y
BRIDGE_W = 8.0


def _prism(name, pts, y0, y1, mats, mat):
    """Extrudes a convex (x, z) outline between y0 and y1."""
    bm = bmesh.new()
    a = [bm.verts.new((x, y0, z)) for x, z in pts]
    b = [bm.verts.new((x, y1, z)) for x, z in pts]
    bm.faces.new(a)
    bm.faces.new(list(reversed(b)))
    for i in range(len(pts)):
        j = (i + 1) % len(pts)
        bm.faces.new((a[i], a[j], b[j], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return mk.new_object(name, bm, [mat], mats)


def _gable_roof(hw, eave, ridge, y0, y1, mats, over=0.9):
    """Timber roof slabs with a thick layer of snow; ridge along Y."""
    p = []
    slope = (ridge - eave) / hw
    xe, ze = hw + over, eave - slope * over
    for sx in (1.0, -1.0):
        for mat, lo, hi, inset in (("wood", 0.0, 0.18, 0.0), ("snow", 0.18, 0.62, 0.12)):
            xo = xe - inset
            zo = ze + slope * inset
            pts = [(sx * xo, zo + lo), (0.0, ridge + lo), (0.0, ridge + hi), (sx * xo, zo + hi)]
            p.append(_prism("roof", pts, y0 - over + inset, y1 + over - inset, mats, mat))
    return p


def _window(x, y, z, w, h, axis, sign, mats):
    """Lit window with frame and shutters on a wall facing `sign` along `axis`."""
    p = []

    def part(du, dz, su, sz, out, mat):
        if axis == "Y":
            return mk.box("win", (x + du, y + sign * out, z + dz), (su, 0.06, sz), mats, mat)
        return mk.box("win", (x + sign * out, y + du, z + dz), (0.06, su, sz), mats, mat)

    p.append(part(0, 0, w + 0.2, h + 0.2, 0.03, "trim_white"))
    p.append(part(0, 0, w, h, 0.05, "window_warm"))
    p.append(part(0, 0, 0.06, h, 0.07, "trim_white"))
    p.append(part(0, 0, w, 0.06, 0.07, "trim_white"))
    for s in (-1, 1):
        p.append(part(s * (w / 2 + 0.38), 0, 0.5, h + 0.15, 0.04, "paint_red"))
    p.append(part(0, -h / 2 - 0.16, w + 0.4, 0.12, 0.10, "snow"))
    return p


def chalet(rnd, mats):
    """9 x 8 m footprint, 8 m tall; the gable front faces -Y."""
    hw, hl = 4.0, 3.6
    p = [mk.box("base", (0, 0, 0.6), (hw * 2 + 0.3, hl * 2 + 0.3, 1.2), mats, "rock_grey", 0.05),
         mk.box("walls", (0, 0, 2.7), (hw * 2, hl * 2, 3.2), mats, "timber")]
    p.append(_prism("gable", [(-hw, 4.2), (hw, 4.2), (0, 7.1)], -hl, hl, mats, "timber"))
    for k in range(9):                                        # log courses
        z = 1.35 + k * 0.34
        for s in (1, -1):
            p.append(mk.box("log", (s * hw, 0, z), (0.12, hl * 2 + 0.5, 0.2), mats, "timber",
                            0.04, segments=1))
            p.append(mk.box("log", (0, s * hl, z), (hw * 2 + 0.5, 0.12, 0.2), mats, "timber",
                            0.04, segments=1))
    p += _gable_roof(hw, 4.2, 7.1, -hl, hl, mats)
    p.append(mk.box("door", (0, -hl - 0.12, 2.2), (1.2, 0.12, 2.1), mats, "paint_red", 0.02))
    for x in (-2.4, 2.4):
        p += _window(x, -hl - 0.1, 2.6, 1.0, 1.1, "Y", -1, mats)
        p += _window(x, hl + 0.1, 2.6, 1.0, 1.1, "Y", 1, mats)
    p += _window(0, -hl - 0.02, 5.4, 1.1, 1.0, "Y", -1, mats)
    for s in (1, -1):
        for y in (-1.7, 1.7):
            p += _window(s * (hw + 0.1), y, 2.6, 1.0, 1.1, "X", s, mats)
    p.append(mk.box("balcony", (0, -hl - 0.55, 4.45), (5.6, 1.0, 0.14), mats, "wood"))
    p.append(mk.box("balcony_rail", (0, -hl - 1.0, 5.15), (5.6, 0.08, 0.1), mats, "wood"))
    p.append(mk.box("balcony_snow", (0, -hl - 1.0, 5.24), (5.6, 0.14, 0.1), mats, "snow", 0.03))
    for k in range(15):
        p.append(mk.box("baluster", (-2.7 + k * 0.386, -hl - 1.0, 4.8), (0.1, 0.05, 0.7), mats,
                        "wood"))
    p.append(mk.box("chimney", (2.0, 1.4, 6.9), (0.9, 0.9, 2.6), mats, "rock_grey", 0.03))
    p.append(mk.box("chimney_snow", (2.0, 1.4, 8.3), (1.05, 1.05, 0.26), mats, "snow", 0.09))
    for k in range(5):                                        # firewood against the wall
        for r in range(3):
            p.append(mk.cylinder("firewood", (hw + 0.4, -0.7 + k * 0.32, 0.2 + r * 0.3), 0.15,
                                 0.6, mats, "wood_grey", "X", 8))
    return p


def station(rnd, mats):
    """20 x 9 m: platform on the track side (-Y), building behind, canopy over the platform."""
    p = [mk.box("platform", (0, -2.7, 0.45), (20, 3.6, 0.9), mats, "concrete", 0.04),
         mk.box("edge", (0, -4.4, 0.92), (20, 0.24, 0.05), mats, "paint_yellow"),
         mk.box("yard", (0, 1.8, 0.45), (20, 5.4, 0.9), mats, "rock_grey", 0.04),
         mk.box("yard_snow", (0, 1.9, 0.95), (19.8, 5.2, 0.16), mats, "snow", 0.05),
         mk.box("walls", (0, 1.9, 2.8), (13, 4.6, 3.8), mats, "paint_cream"),
         mk.box("plinth", (0, 1.9, 1.3), (13.1, 4.7, 0.8), mats, "rock_grey", 0.03)]
    # Roof ridge along X: build along Y, then turn it.
    roof = _gable_roof(2.3, 4.7, 6.7, -6.5, 6.5, mats, 0.7)
    roof.append(_prism("gable", [(-2.3, 4.7), (2.3, 4.7), (0, 6.7)], -6.4, 6.4, mats, "timber"))
    mk.bake_transforms(roof)
    for o in roof:
        o.rotation_euler = (0, 0, math.pi / 2)
        o.location = (0, 1.9, 0)
    p += roof
    p.append(mk.box("canopy", (0, -2.0, 4.15), (15, 3.4, 0.16), mats, "wood", rot=(0.08, 0, 0)))
    p.append(mk.box("canopy_snow", (0, -2.0, 4.38), (14.8, 3.2, 0.3), mats, "snow", 0.1,
                    rot=(0.08, 0, 0)))
    for x in (-6.6, -2.2, 2.2, 6.6):
        p.append(mk.box("post", (x, -3.4, 2.45), (0.2, 0.2, 3.2), mats, "timber", 0.02))
        p.append(mk.tube("brace", (x, -3.4, 3.3), (x, -2.4, 4.0), 0.06, mats, "timber", 6))
    for x in (-5.0, -2.6, 2.6, 5.0):
        p += _window(x, -0.4, 2.7, 1.0, 1.3, "Y", -1, mats)
        p += _window(x, 4.2, 2.7, 1.0, 1.3, "Y", 1, mats)
    p.append(mk.box("door", (0, -0.45, 2.1), (1.4, 0.12, 2.3), mats, "paint_red", 0.02))
    p.append(mk.box("sign", (0, -3.7, 3.75), (4.2, 0.1, 0.7), mats, "paint_teal", 0.03))
    p.append(mk.box("sign_line", (0, -3.76, 3.75), (3.6, 0.03, 0.24), mats, "trim_white"))
    p.append(mk.cylinder("clock", (3.6, -3.7, 3.55), 0.36, 0.14, mats, "trim_white", "Y", 20))
    p.append(mk.cylinder("clock_rim", (3.6, -3.68, 3.55), 0.42, 0.12, mats, "trim_black", "Y", 20))
    p.append(mk.box("hand", (3.6, -3.79, 3.65), (0.04, 0.03, 0.24), mats, "trim_black"))
    p.append(mk.box("hand", (3.68, -3.79, 3.55), (0.18, 0.03, 0.04), mats, "trim_black"))
    for x in (-8.3, 8.3):
        p.append(mk.box("bench", (x, -1.7, 1.35), (1.8, 0.5, 0.1), mats, "wood"))
        p.append(mk.box("bench_leg", (x, -1.7, 1.1), (1.4, 0.3, 0.42), mats, "rim_dark"))
        p.append(mk.cylinder("lamp_post", (x + 0.9, -3.6, 2.5), 0.06, 3.2, mats, "rim_dark", "Z",
                             8))
        p.append(mk.box("lamp", (x + 0.9, -3.6, 4.2), (0.3, 0.3, 0.4), mats, "lamp", 0.04))
    return p


def tunnel_portal(rnd, mats):
    """Stone portal facing -Y: 15 m wide, 9.5 m tall, opening 6 m wide and 6.4 m high."""
    body = mk.box("portal", (0, 2.5, 4.4), (15, 5.0, 8.8), mats, "rock_grey")
    arch = mk.cylinder("cut", (0, 1.0, 3.4), 3.0, 8.0, mats, "trim_black", "Y", 32)
    leg = mk.box("cut", (0, 1.0, 1.5), (6.0, 8.0, 3.8), mats, "trim_black")
    mk.bake_transforms([body, arch, leg])
    mk.boolean_cut(body, arch, "trim_black", mats)
    mk.boolean_cut(body, leg, "trim_black", mats)
    p = [body, mk.box("dark", (0, 4.6, 3.3), (6.4, 0.2, 6.8), mats, "trim_black")]
    for k in range(13):                                       # voussoirs
        a = math.pi * k / 12
        p.append(mk.box("stone", (3.35 * math.cos(a), -0.12, 3.4 + 3.35 * math.sin(a)),
                        (0.74, 0.4, 0.80), mats, "concrete", 0.05, rot=(0.0, -a, 0.0), segments=1))
    for sx in (-1, 1):
        for k in range(5):
            p.append(mk.box("quoin", (sx * 3.4, -0.12, 0.35 + k * 0.62),
                            (0.9 if k % 2 else 0.7, 0.4, 0.58), mats, "concrete", 0.05,
                            segments=1))
        p.append(mk.box("buttress", (sx * 6.7, -0.4, 4.2), (1.5, 1.2, 8.4), mats, "rock_grey",
                        0.08))
        p.append(mk.box("buttress_snow", (sx * 6.7, -0.4, 8.55), (1.6, 1.3, 0.4), mats, "snow",
                        0.12))
    p.append(mk.box("cornice", (0, 0.1, 8.7), (13, 0.8, 0.5), mats, "concrete", 0.05))
    p.append(mk.box("cap", (0, 2.6, 9.15), (15.2, 5.4, 0.7), mats, "snow", 0.25))
    for k in range(17):                                       # icicles under the cornice
        x = -5.6 + k * 0.7
        n = rnd.uniform(0.3, 0.9)
        p.append(mk.lathe("icicle", [(0.0, -n), (0.07, 0.0)], 5, mats, "icicle", "Z",
                          (x, -0.2, 8.48)))
    return p


def bridge(rnd, mats):
    """Timber deck on stone abutments over the track (which runs along X); drive along Y."""
    hw = BRIDGE_W / 2
    p = [mk.box("deck", (0, 0, BRIDGE_TOP - 0.3), (BRIDGE_W, BRIDGE_HALF * 2, 0.44), mats, "wood")]
    for k in range(20):
        y = -BRIDGE_HALF + 0.25 + k * 0.5
        p.append(mk.box("plank", (0, y, BRIDGE_TOP - 0.05), (BRIDGE_W, 0.46, 0.08), mats,
                        "wood_grey" if k % 3 else "wood"))
    for x in (-2.6, 0.0, 2.6):
        p.append(mk.box("girder", (x, 0, BRIDGE_TOP - 0.62), (0.3, BRIDGE_HALF * 2, 0.24), mats,
                        "rim_dark"))
    for s in (-1, 1):
        p.append(mk.box("abutment", (0, s * (BRIDGE_HALF - 0.4), 2.2), (BRIDGE_W + 0.5, 0.8, 4.4),
                        mats, "rock_grey", 0.05))
        p.append(mk.box("wheel_snow", (s * (hw - 0.75), 0, BRIDGE_TOP), (1.0, 10.0, 0.06), mats,
                        "snow", 0.02))
        p.append(mk.box("rail", (s * (hw + 0.1), 0, BRIDGE_TOP + 0.75), (0.16, 10.2, 0.2), mats,
                        "timber"))
        p.append(mk.box("rail_snow", (s * (hw + 0.1), 0, BRIDGE_TOP + 0.9), (0.2, 10.2, 0.12),
                        mats, "snow", 0.04))
        p.append(mk.box("rail", (s * (hw + 0.1), 0, BRIDGE_TOP + 0.35), (0.1, 10.2, 0.14), mats,
                        "timber"))
        for k in range(6):
            p.append(mk.box("post", (s * (hw + 0.1), -4.9 + k * 1.96, BRIDGE_TOP + 0.2),
                            (0.22, 0.22, 1.5), mats, "timber"))
    return p
