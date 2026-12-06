"""Farm props (look round 2, ADR 0017): shallow pond (water disc + mud bank + reeds + stones),
grain silo, water-pumping windmill, round hay bale, timber ranch fence. Real metres, Blender
Z-up. The pond's water material is mapped on import to `assets/look/water_surface.tres`; its UV.x
is the normalised distance from the centre (shader edge fade).
"""
import math

import bmesh

import _mesh_kit as mk

POND_R = 6.0          # = radius of the WaterZone cylinder in `arenas/prefabs/water_pool.tscn`
POND_SQUASH = 1.0    # keep circular: the zone is an unscaled cylinder (Jolt)
WATER_Z = 0.10


def _outline(rnd, n):
    harm = [(rnd.uniform(0.03, 0.07), rnd.uniform(0, 6.28), k) for k in (2, 3, 5)]
    return [1.0 + sum(a * math.sin(f * 2 * math.pi * i / n + ph) for a, ph, f in harm)
            for i in range(n)]


def pond(rnd, mats):
    n, rings = 40, 6
    shape = _outline(rnd, n)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    grid = []
    for r in range(rings + 1):
        t = r / rings
        row = []
        for i in range(n):
            a = 2 * math.pi * i / n
            rr = POND_R * t * shape[i] * 0.97
            row.append(bm.verts.new((rr * math.cos(a), rr * math.sin(a) * POND_SQUASH, WATER_Z)))
        grid.append(row)
    for r in range(rings):
        for i in range(n):
            j = (i + 1) % n
            f = bm.faces.new((grid[r][i], grid[r][j], grid[r + 1][j], grid[r + 1][i]))
            for loop in f.loops:
                v = loop.vert.co
                d = math.hypot(v.x, v.y / POND_SQUASH) / POND_R
                loop[uv].uv = (min(1.0, d), 0.5)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    water = mk.new_object("water", bm, ["water"], mats)
    for poly in water.data.polygons:
        poly.use_smooth = True
    # Mud bank: low lip from the waterline out to 1.3 x the outline, fading into the ground.
    bm = bmesh.new()
    prof = [(0.92, WATER_Z - 0.02), (1.0, WATER_Z + 0.03), (1.08, 0.08), (1.18, -0.02)]
    loops = []
    for k, (f, z) in enumerate(prof):
        loops.append([bm.verts.new((POND_R * f * shape[i] * math.cos(2 * math.pi * i / n),
                                    POND_R * f * shape[i] * math.sin(2 * math.pi * i / n)
                                    * POND_SQUASH, z)) for i in range(n)])
    for a, b in zip(loops, loops[1:]):
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bank = mk.new_object("bank", bm, ["mud"], mats)
    parts = [water, bank]
    # Reed clumps with cattails, and a few stones on the bank.
    for c in range(7):
        a = 2 * math.pi * (c + rnd.uniform(-0.3, 0.3)) / 7
        i = int(a / (2 * math.pi) * n) % n
        cx = POND_R * 1.04 * shape[i] * math.cos(a)
        cy = POND_R * 1.04 * shape[i] * math.sin(a) * POND_SQUASH
        for b in range(rnd.randint(8, 13)):
            x, y = cx + rnd.uniform(-0.6, 0.6), cy + rnd.uniform(-0.5, 0.5)
            h = rnd.uniform(0.9, 1.8)
            tip = (x + rnd.uniform(-0.25, 0.25), y + rnd.uniform(-0.25, 0.25), h)
            parts.append(mk.tube("reed", (x, y, 0.0), tip, 0.02, mats, "reed", 4))
            if b % 4 == 0:
                parts.append(mk.cylinder("cattail", (tip[0], tip[1], h * 0.85), 0.045, 0.22,
                                         mats, "cattail", "Z", 6))
    for s in range(6):
        a = rnd.uniform(0, 2 * math.pi)
        i = int(a / (2 * math.pi) * n) % n
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=1, radius=rnd.uniform(0.25, 0.5))
        for v in bm.verts:
            v.co.z *= 0.55
            v.co.x *= rnd.uniform(0.85, 1.2)
        stone = mk.new_object("stone", bm, ["rock_grey"], mats)
        stone.location = (POND_R * 1.1 * shape[i] * math.cos(a),
                          POND_R * 1.1 * shape[i] * math.sin(a) * POND_SQUASH, 0.05)
        parts.append(stone)
    return parts


def silo(rnd, mats, r=2.2, h=12.0):
    p = [mk.cylinder("base", (0, 0, 0.2), r + 0.25, 0.4, mats, "concrete", "Z", 28),
         mk.cylinder("shell", (0, 0, 0.4 + h / 2), r, h, mats, "galv", "Z", 32)]
    for k in range(9):
        p.append(mk.cylinder("ring", (0, 0, 1.2 + k * 1.3), r + 0.03, 0.06, mats, "rim_dark", "Z",
                             32))
    p.append(mk.lathe("dome", [(r + 0.05, 0.0), (r * 0.8, 0.9), (r * 0.35, 1.6), (0.0, 1.8)], 32,
                      mats, "galv", axis="Z", center=(0, 0, 0.4 + h)))
    p.append(mk.cylinder("cap", (0, 0, h + 2.3), 0.35, 0.3, mats, "rim_dark", "Z", 12))
    for sx in (-0.25, 0.25):
        p.append(mk.tube("ladder", (sx, -r - 0.15, 0.4), (sx, -r - 0.15, h + 0.4), 0.025, mats,
                         "galv", 6))
    for k in range(int(h / 0.45)):
        p.append(mk.tube("rung", (-0.25, -r - 0.15, 0.6 + k * 0.45),
                         (0.25, -r - 0.15, 0.6 + k * 0.45), 0.02, mats, "galv", 5))
    p.append(mk.tube("chute", (r * 0.7, 0, h - 0.5), (r + 2.2, 0, 1.5), 0.25, mats, "galv", 10))
    return p


def windmill(rnd, mats, h=10.0):
    p = []
    base, top = 1.6, 0.35
    corners = [(1, 1), (1, -1), (-1, -1), (-1, 1)]
    for cx, cy in corners:
        p.append(mk.tube("leg", (cx * base, cy * base, 0), (cx * top, cy * top, h), 0.06, mats,
                         "galv", 6))
    for k in range(1, 5):                            # horizontal girts and X bracing
        z0, z1 = h * (k - 1) / 4, h * k / 4
        w0 = base + (top - base) * (k - 1) / 4
        w1 = base + (top - base) * k / 4
        for i in range(4):
            a, b = corners[i], corners[(i + 1) % 4]
            p.append(mk.tube("girt", (a[0] * w1, a[1] * w1, z1), (b[0] * w1, b[1] * w1, z1), 0.03,
                             mats, "galv", 5))
            p.append(mk.tube("x", (a[0] * w0, a[1] * w0, z0), (b[0] * w1, b[1] * w1, z1), 0.02,
                             mats, "galv", 4))
    p.append(mk.box("platform", (0, 0, h), (1.4, 1.4, 0.08), mats, "wood_grey"))
    hub = (0, -0.9, h + 0.9)
    p.append(mk.box("head", (0, -0.2, h + 0.9), (0.35, 1.3, 0.35), mats, "rim_dark", 0.03))
    rotor = [mk.cylinder("hub", hub, 0.22, 0.25, mats, "rim_dark", "Y", 12)]
    for k in range(18):
        a = 2 * math.pi * k / 18
        r0, r1 = 0.4, 1.9
        blade = mk.box("blade", (hub[0] + math.cos(a) * (r0 + r1) / 2, hub[1],
                                 hub[2] + math.sin(a) * (r0 + r1) / 2), (r1 - r0, 0.02, 0.26),
                       mats, "galv")
        blade.rotation_euler = (0.25, -a, 0.0)
        rotor.append(blade)
    rotor.append(mk.cylinder("rim", hub, 1.9, 0.04, mats, "rim_dark", "Y", 24))
    p.append(mk.tube("tail_boom", (0, -0.2, h + 0.9), (0, 1.9, h + 0.9), 0.04, mats, "rim_dark", 6))
    p.append(mk.box("tail", (0, 2.3, h + 0.95), (0.03, 1.2, 0.8), mats, "paint_red"))
    p.append(mk.cylinder("tank", (2.6, 0.5, 0.6), 1.3, 1.2, mats, "galv", "Z", 24))
    p.append(mk.cylinder("tank_water", (2.6, 0.5, 1.15), 1.22, 0.04, mats, "water", "Z", 24))
    return {"body": p, "rotor": rotor, "pivot": hub}


def hay_bale(rnd, mats, r=0.75, w=1.25):
    def groove(s, k):
        return -0.02 if k in (1, 3) else 0.0
    bale = mk.lathe("bale", [(0.0, -w / 2), (r * 0.9, -w / 2), (r, -w / 2 + 0.08), (r, -w / 4),
                             (r, w / 4), (r, w / 2 - 0.08), (r * 0.9, w / 2), (0.0, w / 2)],
                    24, mats, "hay", axis="X", center=(0, 0, r), bumps=groove)
    return [bale]


def ranch_fence(rnd, mats, length=40.0, h=1.9):
    p = []
    n = int(length / 2.5)
    for i in range(n + 1):
        x = -length / 2 + i * 2.5
        post = mk.box("post", (x, 0, h / 2), (0.2, 0.2, h + 0.2), mats, "wood", 0.02)
        post.rotation_euler = (rnd.uniform(-0.03, 0.03), rnd.uniform(-0.03, 0.03), 0.0)
        p.append(post)
    for z in (0.5, 1.1, 1.7):
        for i in range(n):
            x = -length / 2 + (i + 0.5) * 2.5
            rail = mk.box("rail", (x, 0.13, z + rnd.uniform(-0.04, 0.04)), (2.6, 0.07, 0.2), mats,
                          "wood_grey", 0.01)
            rail.rotation_euler = (0.0, rnd.uniform(-0.02, 0.02), 0.0)
            p.append(rail)
    return p
