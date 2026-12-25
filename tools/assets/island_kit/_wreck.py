"""Paradise Island driftwood (T-060): two halves of a wooden sailing ship thrown on the beach (open
ribs, planks missing), a jump ramp from its deck planks, a drift log.
"""
import math

from mathutils import Vector, noise

import _mesh_kit as mk
from _flora import Painter, mix

WOOD = (0.235, 0.155, 0.095)
WOOD_GREY = (0.40, 0.345, 0.28)
WOOD_DARK = (0.060, 0.040, 0.027)
ALGAE = (0.10, 0.125, 0.045)
LENGTH, BEAM, DEPTH = 15.0, 3.3, 4.3


def _hull(u, v):
    """u 0 (break) .. 1 (stem / stern post), v 0 (keel) .. 1 (rail); port side (+X), bow to +Y."""
    taper = max(0.0, 1.0 - u ** 2.6)
    full = math.sin(min(1.0, v * 1.12) * math.pi / 2) ** (0.62 + 0.9 * u)
    flare = 0.10 * v * v * (1 - u)
    x = BEAM * full * taper * (1.0 + flare) + 0.10
    y = LENGTH * u + 1.7 * v * v * u ** 3
    z = DEPTH * v * (1.0 + 0.32 * u * u) + 0.7 * u ** 4 * (1 - v)
    return Vector((x, y, z))


def _plank(paint, p0, p1, w0, w1, n, thick, col0, col1):
    """Flat board between two edges: p = lower edge, w = vector across the board, n = outward."""
    a, b, c, d = p0, p1, p1 + w1, p0 + w0
    o = n * thick
    dark = mix(col0, WOOD_DARK, 0.6)
    paint.face((a + o, b + o, c + o, d + o), (col0, col1, col1, col0), (0,) * 4)
    paint.face((d, c, b, a), (dark,) * 4, (0,) * 4)
    paint.face((d + o, c + o, c, d), (dark,) * 4, (0,) * 4)
    paint.face((a, b, b + o, a + o), (dark,) * 4, (0,) * 4)


def _beam(paint, pts, w, h, up, col):
    """Square timber along a list of points."""
    rings = []
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        side = t.cross(up).normalized() * w * 0.5
        top = side.cross(t).normalized() * h * 0.5
        rings.append((p - side - top, p + side - top, p + side + top, p - side + top))
    dark = mix(col, WOOD_DARK, 0.55)
    for a, b in zip(rings, rings[1:]):
        for k in range(4):
            j = (k + 1) % 4
            c = col if k == 2 else mix(col, dark, 0.5 if k != 0 else 1.0)
            paint.face((a[k], b[k], b[j], a[j]), (c,) * 4, (0,) * 4)
    for r in (rings[0], rings[-1]):
        paint.face(r, (dark,) * 4, (0,) * 4)


def _half_ship(rnd, bow):
    paint = Painter()
    strakes, steps = 13, 15
    for side in (1.0, -1.0):
        m = Vector((side, 1, 1))

        def at(u, v):
            p = _hull(u, v)
            return Vector((p.x * m.x, p.y, p.z))

        for s in range(strakes):
            v0, v1 = (s + 0.05) / strakes, (s + 0.95) / strakes
            start = max(0.0, 0.10 * noise.noise(Vector((s * 0.9, side * 3, 1.0))) + 0.12 * (s / strakes)
                        + rnd.uniform(-0.03, 0.07))
            tone = rnd.uniform(0.0, 1.0)
            for k in range(steps):
                u0, u1 = max(start, k / steps), (k + 1) / steps
                if u1 <= start:
                    continue
                gone = noise.noise(Vector((k * 0.33 + side * 9, s * 0.42, 4.0)))
                if gone > 0.24 and 1 < s < strakes - 1 and k < steps - 2:
                    continue
                p0, p1, q0, q1 = at(u0, v0), at(u1, v0), at(u0, v1), at(u1, v1)
                n = (p1 - p0).cross(q0 - p0).normalized() * side
                base = mix(WOOD, WOOD_GREY, 0.25 + 0.6 * tone * rnd.uniform(0.7, 1.0))
                if s < 3:
                    base = mix(base, ALGAE, 0.75 - 0.2 * s)
                if s == strakes - 2:
                    base = mix(base, (0.30, 0.055, 0.03), 0.55)        # faded red band
                if side > 0:
                    _plank(paint, p0, p1, q0 - p0, q1 - p1, n, 0.07, base, mix(base, WOOD_DARK, rnd.uniform(0, 0.25)))
                else:
                    _plank(paint, p1, p0, q1 - p1, q0 - p0, n, 0.07, base, mix(base, WOOD_DARK, rnd.uniform(0, 0.25)))
        for k in range(11):                                            # ribs, bare at the break
            u = -0.10 + k * 0.095
            top = 1.05 if k > 2 else 0.62 + 0.18 * k + rnd.uniform(-0.1, 0.1)
            pts = []
            for i in range(8):
                p = _hull(max(u, 0.0), top * i / 7)
                pts.append(Vector(((p.x - 0.14) * side, LENGTH * u if u < 0 else p.y, p.z)))
            _beam(paint, pts, 0.20, 0.24, Vector((0, 1, 0)), mix(WOOD_DARK, WOOD, 0.6))
        rail = [at(u / 12, 1.02) for u in range(3, 13)]
        _beam(paint, rail, 0.34, 0.16, Vector((0, 0, 1)), mix(WOOD, WOOD_GREY, 0.5))
    _beam(paint, [Vector((0, LENGTH * t / 8 - 1.6, 0.02 + 0.7 * max(0, t / 8) ** 4)) for t in range(9)],
          0.34, 0.45, Vector((0, 0, 1)), WOOD_DARK)
    stem = [Vector((0, _hull(1.0, i / 6).y + 0.05, _hull(1.0, i / 6).z)) for i in range(7)]
    _beam(paint, stem, 0.34, 0.34, Vector((1, 0, 0)), WOOD)
    for k in range(9):                                                 # deck planks
        y0 = LENGTH * (0.42 + 0.06 * k)
        p = _hull(y0 / LENGTH, 0.80)
        if k in (1, 4):
            continue
        half = p.x - 0.12
        _beam(paint, [Vector((-half, y0, p.z)), Vector((half, y0, p.z))], 0.80, 0.10, Vector((0, 0, 1)),
              mix(WOOD_GREY, WOOD, rnd.uniform(0, 0.6)))
    if bow:
        d = _hull(1.0, 1.0)
        _beam(paint, [Vector((0, d.y - 2.2, d.z - 0.2)), Vector((0, d.y + 2.2, d.z + 1.2)),
                      Vector((0.1, d.y + 4.6, d.z + 2.5))], 0.30, 0.30, Vector((1, 0, 0)), WOOD)
        _mast(paint, Vector((0.1, LENGTH * 0.52, 0.5)), Vector((0.7, LENGTH * 0.46, 8.6)), 0.23)
    else:
        for x in (-1.0, 0.0, 1.0):                                     # stern gallery windows
            _beam(paint, [Vector((x, LENGTH + 0.55, 3.9)), Vector((x, LENGTH + 1.35, 5.4))], 0.16, 0.12,
                  Vector((1, 0, 0)), WOOD_GREY)
        for z, y in ((3.9, 0.5), (4.7, 0.95), (5.5, 1.4)):
            _beam(paint, [Vector((-1.3, LENGTH + y, z)), Vector((1.3, LENGTH + y, z))], 0.2, 0.16,
                  Vector((0, 0, 1)), WOOD)
        _mast(paint, Vector((-0.1, LENGTH * 0.45, 0.5)), Vector((-0.5, LENGTH * 0.40, 6.4)), 0.21)
    objs = paint.finish("wreck", material="driftwood", merge=0.0)
    objs[0].rotation_euler = (math.radians(3.0), math.radians(13.0 if bow else -11.0), 0.0)
    objs[0].location = (0.0, -LENGTH * 0.5, -1.0)
    return objs


def _mast(paint, a, b, r):
    segs = 8
    axis = (b - a).normalized()
    s = axis.cross(Vector((0, 1, 0))).normalized()
    t = axis.cross(s)
    ring = [(s * math.cos(k * math.tau / segs) + t * math.sin(k * math.tau / segs)) for k in range(segs)]
    for k in range(segs):
        j = (k + 1) % segs
        c = mix(WOOD, WOOD_GREY, 0.3 + 0.4 * (k % 2))
        paint.face((a + ring[k] * r, a + ring[j] * r, b + ring[j] * r * 0.7, b + ring[k] * r * 0.7), (c,) * 4, (0,) * 4)
        tip = b + axis * (0.25 + 0.5 * ((k * 5) % 3) / 2)              # splintered end
        paint.face((b + ring[k] * r * 0.7, b + ring[j] * r * 0.7, tip + ring[k] * r * 0.4), (WOOD_GREY,) * 3, (0,) * 3)
    low = a.lerp(b, 0.72)                                              # broken yard with shrouds
    _beam(paint, [low + Vector((-2.6, 0.2, -0.5)), low + Vector((2.0, -0.2, 0.5))], 0.17, 0.17, Vector((0, 1, 0)), WOOD)


def wreck_bow(rnd, _mats):
    return _half_ship(rnd, True)


def wreck_stern(rnd, _mats):
    return _half_ship(rnd, False)


def plank_ramp(rnd, _mats):
    """7.5 m wide, 7 m long, 1.35 m high; low edge at the origin, rising along +Y (Godot -Z)."""
    paint = Painter()
    w, run, rise = 7.5, 7.0, 1.35
    slope = Vector((0, run, rise)).normalized()
    n = Vector((0, -rise, run)).normalized()
    boards = 15
    for k in range(boards):
        x = -w / 2 + w * (k + 0.5) / boards
        a, b = rnd.uniform(-0.25, 0.05), rnd.uniform(-0.05, 0.35)
        col = mix(WOOD, WOOD_GREY, rnd.uniform(0.2, 1.0))
        base = Vector((x, 0, 0))
        length = math.hypot(run, rise)
        _beam(paint, [base + slope * a - n * 0.05, base + slope * (length + b) - n * 0.05], w / boards * 0.93, 0.10, n, col)
    for x in (-3.3, -1.1, 1.1, 3.3):
        _beam(paint, [Vector((x, 0.6, 0.0)), Vector((x, run - 0.1, rise - 0.23))], 0.2, 0.22, n, WOOD_DARK)
        for y in (3.6, 6.7):
            h = rise * y / run - 0.2
            _beam(paint, [Vector((x, y, -0.3)), Vector((x, y, h))], 0.24, 0.24, Vector((0, 1, 0)), WOOD)
    return paint.finish("plank_ramp", material="driftwood", merge=0.0)


def drift_log(rnd, mats):
    paint = Painter()
    segs = 9
    pts = [Vector((-2.6 + 0.65 * k, 0.22 * math.sin(k * 0.8), 0.26 + 0.05 * k)) for k in range(9)]
    prev = None
    for k, p in enumerate(pts):
        r = 0.30 * (1 - 0.055 * k)
        ring = [p + Vector((0, math.cos(a), math.sin(a))) * r * rnd.uniform(0.88, 1.1)
                for a in (j * math.tau / segs for j in range(segs))]
        c = mix(WOOD_GREY, WOOD, rnd.uniform(0.0, 0.4))
        if prev:
            for j in range(segs):
                i = (j + 1) % segs
                paint.face((prev[0][j], ring[j], ring[i], prev[0][i]), (prev[1], c, c, prev[1]), (0,) * 4)
        else:
            paint.face(ring, (mix(WOOD_GREY, WOOD, 0.7),) * segs, (0,) * segs)
        prev = (ring, c)
    paint.face(list(reversed(prev[0])), (WOOD,) * segs, (0,) * segs)
    for x, y, z in ((-0.9, 0.9, 1.0), (0.7, -0.7, 0.95), (1.7, 0.5, 1.15)):
        _beam(paint, [Vector((x, 0, 0.35)), Vector((x + 0.45, y * 0.6, z * 0.75)), Vector((x + 0.6, y, z))],
              0.13, 0.13, Vector((1, 0, 0)), WOOD_GREY)
    return paint.finish("drift_log", material="driftwood")
