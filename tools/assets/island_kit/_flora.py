"""Paradise Island plants (T-060): coconut palms, jungle bush, fern. Vertex-coloured, one material
(`foliage`, mapped on import to `assets/look/foliage_wind.tres`). UV.x = how far the wind moves that
point (0 at the root .. 1 at a frond tip).
"""
import math

import bmesh
import bpy
from mathutils import Vector

BARK_DARK = (0.115, 0.080, 0.052)
BARK = (0.33, 0.255, 0.18)
LEAF_DARK = (0.022, 0.085, 0.014)
LEAF = (0.075, 0.230, 0.030)
LEAF_TIP = (0.21, 0.37, 0.055)
LEAF_DRY = (0.36, 0.25, 0.09)
COCONUT = (0.13, 0.17, 0.035)


def mix(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def vertex_color_material(name):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.use_backface_culling = False
    tree = mat.node_tree
    bsdf = tree.nodes["Principled BSDF"]
    col = tree.nodes.new("ShaderNodeVertexColor")
    col.layer_name = "Col"
    tree.links.new(col.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.7
    return mat


class Painter:
    """Builds one mesh from faces with a colour and a wind weight per corner."""

    def __init__(self):
        self.bm = bmesh.new()
        self.layer = self.bm.loops.layers.float_color.new("Col")
        self.uv = self.bm.loops.layers.uv.new("UVMap")

    def face(self, points, colors, sway):
        f = self.bm.faces.new([self.bm.verts.new(p) for p in points])
        for loop, c, w in zip(f.loops, colors, sway):
            loop[self.layer] = (*c, 1.0)
            loop[self.uv].uv = (w, 0.0)

    def finish(self, name, material="foliage", merge=0.0005):
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=merge)
        self.bm.normal_update()
        mesh = bpy.data.meshes.new(name)
        self.bm.to_mesh(mesh)
        self.bm.free()
        mesh.materials.append(vertex_color_material(material))
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        return [obj]


def _trunk(paint, height, lean, bend, radius, rnd, rings=11, segs=7):
    """Curved, ringed trunk; returns the crown position and direction."""
    turn = rnd.uniform(0, math.tau)
    side = Vector((math.cos(turn), math.sin(turn), 0.0))

    def centre(t):
        return side * (lean * t + bend * t * t) + Vector((0, 0, height * t - 0.4 * (1 - t)))

    prev = None
    for k in range(rings + 1):
        t = k / rings
        r = radius * (1.0 - 0.45 * t) * (1.0 + 0.75 * max(0.0, 1.0 - t * 7.0))
        for flare, tone in ((1.0, 0.25), (0.86, 1.0)) if 0 < k < rings else ((1.0, 0.6),):
            ring = [centre(t) + Vector((math.cos(a), math.sin(a), 0)) * r * flare
                    for a in (math.tau * s / segs for s in range(segs))]
            col = mix(BARK_DARK, BARK, tone * rnd.uniform(0.75, 1.0))
            if prev is not None:
                pr, pc, pt = prev
                for s in range(segs):
                    j = (s + 1) % segs
                    paint.face((pr[s], pr[j], ring[j], ring[s]), (pc, pc, col, col),
                               (0.35 * pt * pt,) * 2 + (0.35 * t * t,) * 2)
            prev = (ring, col, t)
    return centre(1.0), (centre(1.0) - centre(0.9)).normalized()


def _frond(paint, root, yaw, pitch, length, droop, rnd, pairs, dry=0.0, weight=0.35):
    """Arched midrib with two rows of drooping leaflets."""
    out = Vector((math.cos(yaw), math.sin(yaw), 0.0))
    across = Vector((-out.y, out.x, 0.0))
    twist = rnd.uniform(-0.25, 0.25)
    pos, ang = root.copy(), pitch
    pts = [pos.copy()]
    for _ in range(pairs + 1):
        pos = pos + (out * math.cos(ang) + Vector((0, 0, math.sin(ang)))) * (length / (pairs + 1))
        ang -= droop / (pairs + 1)
        pts.append(pos.copy())
    shade = rnd.uniform(0.7, 1.0)
    for k in range(pairs):
        t = (k + 0.6) / pairs
        a, b = pts[k], pts[k + 1]
        along = (b - a).normalized()
        up = across.cross(along) * -1.0
        if up.z < 0:
            up = -up
        reach = length * 0.30 * math.sin(math.pi * (0.16 + 0.80 * t) ** 0.8) + 0.10
        w0, w1 = weight + (1 - weight) * (k / pairs) ** 1.5, weight + (1 - weight) * ((k + 1) / pairs) ** 1.5
        base = mix(mix(LEAF_DARK, LEAF, shade), LEAF_DRY, dry)
        tipc = mix(mix(LEAF, LEAF_TIP, shade * (0.45 + 0.55 * t)), LEAF_DRY, dry)
        for s in (1.0, -1.0):
            hang = 0.30 + 0.45 * t + rnd.uniform(-0.12, 0.12) + twist * s
            tip = a + along * (reach * 0.75) + across * s * reach * math.cos(hang) * 0.92 \
                - up * reach * math.sin(hang)
            mid_a = a + (tip - a) * 0.5 + up * reach * 0.09 - along * 0.02
            mid_b = b + (tip - b) * 0.46 + up * reach * 0.09
            mid = mix(base, tipc, 0.5)
            paint.face((a, b, mid_b, mid_a) if s < 0 else (b, a, mid_a, mid_b),
                       (base, base, mid, mid), (w0, w1, w1, w1) if s < 0 else (w1, w0, w1, w1))
            paint.face((mid_a, mid_b, tip) if s < 0 else (mid_b, mid_a, tip), (mid, mid, tipc),
                       (w1, w1, min(1.0, w1 + 0.12)))


def _palm(rnd, height, lean, bend, fronds, length, pairs=9, radius=0.24):
    paint = Painter()
    crown, _ = _trunk(paint, height, lean, bend, radius, rnd)
    golden = math.pi * (3 - math.sqrt(5))
    for k in range(fronds):
        t = k / (fronds - 1)                                   # 0 young and upright .. 1 old, hanging
        _frond(paint, crown + Vector((0, 0, 0.1 - 0.25 * t)), k * golden + rnd.uniform(-0.2, 0.2),
               math.radians(70 - 92 * t + rnd.uniform(-7, 7)), length * rnd.uniform(0.85, 1.05) * (0.75 + 0.25 * math.sin(math.pi * min(1, t + 0.25))),
               math.radians(62 + 42 * (1 - t) + rnd.uniform(-10, 10)), rnd, pairs,
               dry=0.75 if t > 0.94 else 0.0)
    for k in range(5):                                         # coconuts
        a = k * math.tau / 5 + 0.4
        c = crown + Vector((math.cos(a) * 0.27, math.sin(a) * 0.27, -0.22 - 0.08 * (k % 2)))
        top, low = c + Vector((0, 0, 0.17)), c - Vector((0, 0, 0.17))
        rim = [c + Vector((math.cos(b), math.sin(b), 0)) * 0.15 for b in (j * math.tau / 5 for j in range(5))]
        for j in range(5):
            i = (j + 1) % 5
            paint.face((rim[j], rim[i], top), (COCONUT, COCONUT, mix(COCONUT, LEAF_TIP, 0.4)), (0.35,) * 3)
            paint.face((rim[i], rim[j], low), (COCONUT, COCONUT, BARK_DARK), (0.35,) * 3)
    return paint.finish("palm")


def palm_a(rnd, _mats):
    return _palm(rnd, 9.6, 0.7, 1.7, 17, 4.6)


def palm_b(rnd, _mats):
    return _palm(rnd, 7.4, 1.1, 2.6, 16, 4.3)


def palm_c(rnd, _mats):
    return _palm(rnd, 5.2, 0.3, 0.8, 15, 3.8, radius=0.2)


def jungle_bush(rnd, _mats):
    """Broad glossy leaves around low stems (banana / monstera look)."""
    paint = Painter()
    for k in range(17):
        t = k / 16
        yaw = k * 2.4 + rnd.uniform(-0.3, 0.3)
        out, across = Vector((math.cos(yaw), math.sin(yaw), 0)), Vector((-math.sin(yaw), math.cos(yaw), 0))
        length, pitch = rnd.uniform(1.3, 1.9) * (1.1 - 0.35 * t), math.radians(80 - 58 * t)
        droop, width = math.radians(rnd.uniform(65, 100)), rnd.uniform(0.26, 0.38)
        pos, ang, prev = Vector((out.x * 0.12, out.y * 0.12, -0.05)), pitch, None
        tone = rnd.uniform(0.55, 1.0)
        for s in range(6):
            u = s / 5
            half = width * math.sin(math.pi * (0.06 + 0.92 * u) ** 0.75) if s else 0.02
            fold = Vector((0, 0, half * 0.45))
            row = (pos + across * half + fold, pos.copy(), pos - across * half + fold)
            col = mix(mix(LEAF_DARK, LEAF, tone), mix(LEAF, LEAF_TIP, 0.55), u)
            if prev:
                (l0, m0, r0), c0, u0 = prev
                rib = mix(c0, LEAF_TIP, 0.35)
                paint.face((l0, m0, row[1], row[0]), (c0, rib, mix(col, LEAF_TIP, 0.35), col), (u0 * .5, u0 * .5, u * .5, u * .5))
                paint.face((m0, r0, row[2], row[1]), (rib, c0, col, mix(col, LEAF_TIP, 0.35)), (u0 * .5, u0 * .5, u * .5, u * .5))
            prev = (row, col, u)
            pos = pos + (out * math.cos(ang) + Vector((0, 0, math.sin(ang)))) * length / 5
            ang -= droop / 5
    return paint.finish("jungle_bush")


def fern(rnd, _mats):
    paint = Painter()
    for k in range(9):
        _frond(paint, Vector((0, 0, 0.0)), k * math.tau / 9 + rnd.uniform(-0.2, 0.2),
               math.radians(rnd.uniform(48, 72)), rnd.uniform(0.9, 1.25), math.radians(rnd.uniform(75, 110)),
               rnd, 6, weight=0.05)
    return paint.finish("fern")


def beach_grass(rnd, _mats):
    """Tuft of long sea grass for the edge of the sand."""
    paint = Painter()
    for k in range(20):
        yaw, r = rnd.uniform(0, math.tau), rnd.uniform(0.0, 0.28)
        a = Vector((math.cos(yaw) * r, math.sin(yaw) * r, -0.05))
        lean = Vector((math.cos(yaw), math.sin(yaw), 0)) * rnd.uniform(0.12, 0.5)
        h, side = rnd.uniform(0.45, 0.85), Vector((-math.sin(yaw), math.cos(yaw), 0)) * 0.028
        c0, c1 = mix(LEAF, LEAF_DRY, 0.35), mix(LEAF_TIP, LEAF_DRY, rnd.uniform(0.2, 0.7))
        m = a + lean * 0.4 + Vector((0, 0, h * 0.62))
        paint.face((a - side, a + side, m + side * 0.8, m - side * 0.8), (c0, c0, c1, c1), (0, 0, .3, .3))
        paint.face((m - side * 0.8, m + side * 0.8, a + lean + Vector((0, 0, h))), (c1, c1, c1), (.3, .3, .7))
    return paint.finish("beach_grass")
