"""Drive-through 1970s red barn (look round 2, ADR 0017): 10 x 14 m, gambrel roof with a
cupola, 6 x 4.3 m openings at both gable ends with slid-open X-brace doors, board-and-batten
walls, hay stacks along the inside walls. Blender Z-up; +Y = Godot -Z = the drive direction.
Collision lives in `arenas/prefabs/barn.tscn` (boxes matching these dimensions).
"""
import bmesh

import _mesh_kit as mk

W, L, H = 10.0, 14.0, 4.6          # width (x), length (y), eave height
DOOR_W, DOOR_H = 6.0, 4.3
KNEE = (3.6, 6.6)                    # gambrel knee (x, z)
RIDGE = 8.2
T = 0.25                             # wall thickness


def prism(name, pts, y0, y1, mats, mat):
    """Extrudes a convex (x, z) outline between y0 and y1."""
    bm = bmesh.new()
    a = [bm.verts.new((x, y0, z)) for x, z in pts]
    b = [bm.verts.new((x, y1, z)) for x, z in pts]
    bm.faces.new(a)
    bm.faces.new(list(reversed(b)))
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((a[i], a[j], b[j], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return mk.new_object(name, bm, [mat], mats)


def _gable(y, mats):
    hw = W / 2
    s = 1.0 if y > 0 else -1.0
    y0, y1 = y - s * T / 2, y + s * T / 2
    p = []
    for sx in (1.0, -1.0):                           # wall pieces beside the opening
        p.append(mk.box("gable_side", (sx * (DOOR_W / 2 + (hw - DOOR_W / 2) / 2), y, H / 2),
                        (hw - DOOR_W / 2, T, H), mats, "barn_red"))
    p.append(mk.box("header", (0, y, (DOOR_H + H) / 2), (DOOR_W, T, H - DOOR_H), mats,
                    "barn_red"))
    p.append(prism("gable_top", [(-hw, H), (hw, H), (KNEE[0], KNEE[1]), (0.0, RIDGE),
                                 (-KNEE[0], KNEE[1])], y0, y1, mats, "barn_red"))
    # White trim: door frame, loft door, corner boards.
    f = y + s * (T / 2 + 0.03)
    p.append(mk.box("frame_top", (0, f, DOOR_H + 0.1), (DOOR_W + 0.4, 0.06, 0.2), mats,
                    "trim_white"))
    for sx in (1.0, -1.0):
        p.append(mk.box("frame_side", (sx * (DOOR_W / 2 + 0.1), f, DOOR_H / 2), (0.2, 0.06,
                                                                                  DOOR_H), mats,
                        "trim_white"))
        p.append(mk.box("corner", (sx * (hw - 0.08), f, H / 2), (0.2, 0.06, H), mats,
                        "trim_white"))
    p.append(mk.box("loft_door", (0, f, 6.2), (1.8, 0.06, 1.6), mats, "trim_white"))
    p.append(mk.box("loft_dark", (0, f + s * 0.02, 6.2), (1.4, 0.04, 1.2), mats, "trim_black"))
    p.append(mk.box("hay_hook", (0, f + s * 0.4, 7.25), (0.12, 0.9, 0.12), mats, "rim_dark"))
    # Slid-open doors with white X braces, and the rail they hang from.
    p.append(mk.box("rail", (0, f + s * 0.12, DOOR_H + 0.3), (W + 2.0, 0.08, 0.1), mats,
                    "rim_dark"))
    for sx in (1.0, -1.0):
        dx = sx * (DOOR_W / 2 + 1.35)
        dy = f + s * 0.12
        p.append(mk.box("door", (dx, dy, DOOR_H / 2 + 0.05), (2.6, 0.1, DOOR_H - 0.1), mats,
                        "barn_red", 0.01))
        for k, rot in ((0, 1.0), (1, -1.0)):
            p.append(mk.box("brace", (dx, dy + s * 0.06, DOOR_H / 2 + 0.05), (0.16, 0.04, 4.6),
                            mats, "trim_white", rot=(0.0, rot * 0.55, 0.0)))
        p.append(mk.box("door_frame", (dx, dy + s * 0.06, DOOR_H / 2 + 0.05), (2.6, 0.04, 0.16),
                        mats, "trim_white"))
    return p


def _roof(mats):
    hw = W / 2
    p = []
    slopes = [((hw + 0.35, H - 0.15), KNEE), (KNEE, (0.0, RIDGE + 0.05))]
    for sx in (1.0, -1.0):
        for (x0, z0), (x1, z1) in slopes:
            pts = [(sx * x0, z0), (sx * x1, z1), (sx * x1, z1 + 0.14), (sx * x0, z0 + 0.14)]
            if sx < 0:
                pts = list(reversed(pts))
            p.append(prism("roof", pts, -L / 2 - 0.4, L / 2 + 0.4, mats, "roof_tin"))
    p.append(mk.box("cupola", (0, 0, RIDGE + 0.6), (1.4, 1.4, 1.2), mats, "trim_white", 0.02))
    for sy in (1.0, -1.0):
        for k in range(4):
            p.append(mk.box("louver", (0, sy * 0.71, RIDGE + 0.3 + k * 0.22), (1.0, 0.03, 0.06),
                            mats, "trim_black"))
    p.append(prism("cupola_roof", [(-0.95, RIDGE + 1.2), (0.95, RIDGE + 1.2), (0.0, RIDGE + 1.9)],
                   -0.95, 0.95, mats, "roof_tin"))
    p.append(mk.tube("vane_post", (0, 0, RIDGE + 1.9), (0, 0, RIDGE + 2.9), 0.03, mats,
                     "rim_dark", 6))
    p.append(mk.box("vane_arrow", (0, 0, RIDGE + 2.6), (0.05, 1.1, 0.05), mats, "rim_dark"))
    p.append(mk.box("vane_tail", (0, 0.5, RIDGE + 2.6), (0.03, 0.25, 0.3), mats, "rim_dark"))
    return p


def barn(rnd, mats):
    hw = W / 2
    p = []
    for sx in (1.0, -1.0):                           # long walls with battens and windows
        p.append(mk.box("wall", (sx * hw, 0, H / 2), (T, L, H), mats, "barn_red"))
        for k in range(int(L / 0.7) + 1):
            p.append(mk.box("batten", (sx * (hw + T / 2 + 0.02), -L / 2 + k * 0.7, H / 2),
                            (0.04, 0.08, H), mats, "barn_red"))
        for y in (-3.5, 3.5):
            p.append(mk.box("window", (sx * (hw + T / 2 + 0.04), y, 2.9), (0.05, 1.3, 1.1), mats,
                            "trim_white"))
            p.append(mk.box("glass", (sx * (hw + T / 2 + 0.06), y, 2.9), (0.04, 1.0, 0.8), mats,
                            "glass"))
        p.append(mk.box("base", (sx * (hw + 0.05), 0, 0.2), (T + 0.1, L + 0.1, 0.4), mats,
                        "concrete"))
    for y in (L / 2, -L / 2):
        p += _gable(y, mats)
    p += _roof(mats)
    for y in (-3.5, 0.0, 3.5):                       # tie beams inside
        p.append(mk.box("beam", (0, y, H - 0.2), (W - 0.3, 0.25, 0.3), mats, "wood"))
    p.append(mk.box("lamp", (0, 0, H - 0.6), (0.4, 0.4, 0.15), mats, "lamp"))
    # Hay stacks along both inside walls (collision: one box per side in the prefab).
    for sx in (1.0, -1.0):
        for k in range(8):
            y = -5.25 + k * 1.5
            tiers = 2 if k % 3 else 3
            for t in range(tiers):
                p.append(mk.box("bale", (sx * (hw - 0.85), y + rnd.uniform(-0.08, 0.08),
                                         0.3 + t * 0.6), (1.1, 1.35, 0.58), mats, "hay", 0.05,
                                rot=(0.0, 0.0, rnd.uniform(-0.06, 0.06))))
    return p
