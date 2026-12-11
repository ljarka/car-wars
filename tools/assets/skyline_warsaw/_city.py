"""The Warsaw panorama city (T-046), built around the camera at the origin. Positions are given
as the game's panorama column `u` (0..1, as `look_sky.gdshader` samples it) and a distance:
`at(u, d)` converts to Blender XY (Godot -Z = Blender +Y). Landmarks are original stylised
buildings inspired by the centre's skyline: a stepped palace tower with a spire, a tall glass
tower with a mast, a twisted white-ribbon tower and glass offices; panel blocks and a tree belt
ring the estate. Deterministic (seeded)."""
import math
import random

from _geo import Builder

CENTRE_U = 0.28      # main downtown cluster
SECOND_U = 0.745     # smaller office cluster on the far side
NEAR = 0.45         # downtown distances below are scaled by this (closer = larger on screen)
GLASS = ("glass_blue", "glass_teal", "glass_dark", "glass_silver")


def at(u, d):
    a = (u - 0.5) * 2 * math.pi
    return d * math.sin(a), -d * math.cos(a)


def facing(u):
    """Yaw that turns a box's -Y face toward the camera."""
    return (u - 0.5) * 2 * math.pi + math.pi


def deg(offset_deg):
    """Offset in degrees, positive = to the right on screen (the shader's u grows to the left)."""
    return -offset_deg / 360.0


def tower(b, rng, u, d, w, depth, h, mat, turn=None, crown=True, mast=0.0):
    x, y = at(u, d)
    yaw = facing(u) + (turn if turn is not None else rng.uniform(-0.6, 0.6))
    b.box(mat, x, y, 0.0, w, depth, h, yaw, cap_mat="roof")
    if crown and h > 60:
        b.box(mat, x, y, h, w * 0.8, depth * 0.8, rng.uniform(3, 7), yaw, cap_mat="roof")
    if mast > 0:
        b.cone("mast", x, y, h, h + mast, 1.2, 0.15, 6)


def palace(b, u, d):
    """Stepped tower on wide wings, corner pinnacles on each setback, clock tier, spire."""
    cx, cy = at(u, d)
    yaw = facing(u) + 0.38
    c, s = math.cos(yaw), math.sin(yaw)

    def p(lx, ly):
        return cx + lx * c - ly * s, cy + lx * s + ly * c

    def blk(lx, ly, sx, sy, z0, h, mat="palace"):
        px, py = p(lx, ly)
        b.box(mat, px, py, z0, sx, sy, h, yaw, cap_mat="palace_trim")

    blk(0, 0, 210, 90, 0, 24)
    for side in (-1, 1):
        blk(side * 92, -10, 46, 70, 0, 34)
        blk(side * 60, 20, 40, 40, 24, 14)
    tiers = [(84, 74, 0, 62), (66, 58, 62, 38), (54, 48, 100, 26), (42, 38, 126, 24), (28, 28, 150, 22),
             (22, 22, 172, 10)]
    for sx, sy, z0, h in tiers:
        blk(0, 0, sx, sy, z0, h)
        top = z0 + h
        for kx in (-1, 1):
            for ky in (-1, 1):
                px, py = p(kx * (sx / 2 - 2.5), ky * (sy / 2 - 2.5))
                b.box("palace_trim", px, py, top, 4.5, 4.5, 4.5 if sx > 30 else 3.5, yaw)
                b.cone("palace_trim", px, py, top + (4.5 if sx > 30 else 3.5), top + 8, 1.6, 0.1, 6)
        # Pilaster ribs on the two visible faces catch light and break the walls up.
        for i in range(-int(sx / 12), int(sx / 12) + 1):
            px, py = p(i * 6.0, -sy / 2 - 0.6)
            b.box("palace_trim", px, py, z0, 1.4, 1.2, h - 1.5, yaw)
        for i in range(-int(sy / 12), int(sy / 12) + 1):
            for kx in (-1, 1):
                px, py = p(kx * (sx / 2 + 0.6), i * 6.0)
                b.box("palace_trim", px, py, z0, 1.2, 1.4, h - 1.5, yaw)
    b.cone("palace_trim", cx, cy, 182, 196, 9.5, 7.5, 8)
    b.cone("palace", cx, cy, 196, 214, 6.0, 1.6, 8)
    b.cone("gold", cx, cy, 214, 238, 1.4, 0.08, 6)


def twisted(b, u, d, h=192.0):
    """Ribbon-striped tower whose sail-shaped plan twists and is cut off on a slant at the top."""
    cx, cy = at(u, d)
    yaw0 = facing(u) - 0.5
    rings = []
    zs = [z * h / 48 for z in range(49)]
    for z in zs:
        t = z / h
        yaw = yaw0 + 0.55 * t
        sc = 1.0 + 0.14 * math.sin(math.pi * min(t * 1.4, 1.0))
        cut = 30.0 - max(0.0, t - 0.72) / 0.28 * 48.0
        ring = []
        for i in range(20):
            a = 2 * math.pi * i / 20
            lx, ly = 30.0 * sc * math.cos(a), 17.0 * sc * math.sin(a)
            if ly > 0:
                ly *= 0.55          # flat back
            lx = min(lx, cut)
            ring.append((cx + lx * math.cos(yaw) - ly * math.sin(yaw), cy + lx * math.sin(yaw) + ly * math.cos(yaw)))
        rings.append(ring)
    for i in range(48):
        b.prism("stripes", rings[i], rings[i + 1], zs[i], zs[i + 1], cap=(i == 47))


def varso(b, u, d):
    cx, cy = at(u, d)
    yaw = facing(u) + 0.3
    b.box("glass_silver", cx, cy, 0, 44, 44, 200, yaw, cap_mat="roof")
    b.box("glass_silver", cx, cy, 200, 38, 38, 18, yaw, cap_mat="roof")
    b.box("glass_silver", cx, cy, 218, 30, 30, 12, yaw, cap_mat="roof")
    b.box("mast", cx, cy, 230, 8, 8, 14, yaw)
    b.cone("mast", cx, cy, 244, 312, 2.2, 0.2, 8)
    for k in range(6):  # antenna rings
        b.cone("mast", cx, cy, 252 + k * 9, 253 + k * 9, 3.2, 3.2, 8)


def downtown(b, rng):
    u0 = CENTRE_U
    varso(b, u0 + deg(-15), 1950 * NEAR)
    picks = [(-12.5, 1800, 36, 30, 168, "glass_blue", 0.0), (-10.5, 2100, 40, 34, 150, "glass_teal", 0),
             (-8.5, 1750, 30, 30, 120, "glass_dark", 0), (-7.0, 2300, 44, 36, 205, "glass_blue", 14),
             (-5.0, 2000, 34, 28, 132, "glass_silver", 0), (-3.0, 1700, 46, 34, 140, "office_grey", 0),
             (-1.2, 2250, 30, 30, 110, "glass_teal", 0), (4.6, 2150, 36, 30, 125, "office_white", 0),
             (6.0, 2400, 30, 30, 150, "glass_dark", 0), (14.0, 1900, 42, 36, 175, "glass_teal", 18),
             (16.5, 2300, 34, 30, 145, "glass_blue", 0), (19.0, 2000, 40, 34, 170, "glass_blue", 12),
             (21.5, 2500, 30, 30, 120, "office_grey", 0), (24.0, 2200, 36, 30, 110, "glass_dark", 0),
             (-18.0, 2400, 32, 28, 105, "glass_teal", 0), (-21.0, 2200, 40, 30, 90, "office_white", 0)]
    for du, d, w, dp, h, mat, mast in picks:
        tower(b, rng, u0 + deg(du), d * NEAR, w, dp, h, mat, mast=mast)
    twisted(b, u0 + deg(1.8), 1850 * NEAR)
    palace(b, u0 + deg(9.5), 1550 * NEAR)
    # Mid-rise offices around the cluster.
    for _ in range(110):
        du = rng.gauss(0, 12)
        tower(b, rng, u0 + deg(du), rng.uniform(1500, 2900) * NEAR, rng.uniform(25, 70), rng.uniform(20, 40),
              rng.uniform(25, 70), rng.choice(("office_grey", "office_white", "panel_grey", "glass_dark",
                                               "glass_blue", "brick")))


def second_cluster(b, rng):
    for du, d, h in ((-6, 3100, 150), (-3, 2900, 120), (0, 3300, 180), (2.5, 3000, 110), (5, 3200, 140),
                     (8, 3400, 95)):
        tower(b, rng, SECOND_U + deg(du), d, rng.uniform(30, 44), rng.uniform(26, 36), h, rng.choice(GLASS),
              mast=rng.choice((0, 0, 12)))
    for _ in range(40):
        tower(b, rng, SECOND_U + deg(rng.gauss(0, 9)), rng.uniform(2600, 3800), rng.uniform(25, 60),
              rng.uniform(20, 36), rng.uniform(25, 60), rng.choice(("office_grey", "office_white", "glass_dark")))


def city_ring(b, rng):
    """All-round low city: blocks and offices fading into the haze, panel slabs nearer."""
    for _ in range(1500):
        u = rng.random()
        tower(b, rng, u, rng.uniform(1300, 5000), rng.uniform(20, 90), rng.uniform(14, 40),
              rng.uniform(12, 48), rng.choice(("panel", "panel_grey", "office_grey", "brick", "office_white")),
              crown=False)
    for _ in range(320):
        u = rng.random()
        x, y = at(u, rng.uniform(650, 1250))
        yaw = facing(u) + rng.choice((0.0, math.pi / 2)) + rng.uniform(-0.4, 0.4)
        b.box(rng.choice(("panel", "panel", "panel_grey")), x, y, 0, rng.uniform(50, 110), 13,
              rng.choice((14.5, 28.0, 31.0, 36.0)), yaw, cap_mat="roof")


def tree_belt(b, rng):
    for _ in range(9000):
        u = rng.random()
        d = rng.uniform(420, 760) if rng.random() < 0.8 else rng.uniform(760, 1300)
        x, y = at(u, d)
        r = rng.uniform(4.0, 8.0)
        b.blob("tree", x, y, rng.uniform(5.0, 11.0), r, rng)


def ground(b):
    ring = [(9000 * math.cos(2 * math.pi * i / 48), 9000 * math.sin(2 * math.pi * i / 48)) for i in range(48)]
    b.quad("ground", [(p[0], p[1], 0.0) for p in ring], [(0, 0)] * 48)


def build(mats, seed=46046):
    rng = random.Random(seed)
    b = Builder()
    ground(b)
    downtown(b, rng)
    second_cluster(b, rng)
    city_ring(b, rng)
    tree_belt(b, rng)
    b.build(mats)
