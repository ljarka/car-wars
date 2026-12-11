"""Mesh builder for the Warsaw panorama city (T-046): faces are collected per material and turned
into one object each (thousands of boxes stay fast). UVs are in metres: U along the facade,
V = height, so facade shaders draw windows / floors at real sizes."""
import math

import bpy


class Builder:
    def __init__(self):
        self.parts = {}  # material -> (verts, faces, uvs)

    def _get(self, mat):
        return self.parts.setdefault(mat, ([], [], []))

    def quad(self, mat, pts, uvs):
        verts, faces, uv = self._get(mat)
        base = len(verts)
        verts.extend(pts)
        faces.append(tuple(range(base, base + len(pts))))
        uv.append(uvs)

    def prism(self, mat, ring0, ring1, z0, z1, cap=True, u0=0.0):
        """Loft between two closed XY rings (same count, counter-clockwise) at z0 / z1."""
        n = len(ring0)
        u = u0
        for i in range(n):
            a0, a1 = ring0[i], ring0[(i + 1) % n]
            b0, b1 = ring1[i], ring1[(i + 1) % n]
            w = math.dist(a0, a1)
            self.quad(mat, [(a0[0], a0[1], z0), (a1[0], a1[1], z0), (b1[0], b1[1], z1), (b0[0], b0[1], z1)],
                      [(u, z0), (u + w, z0), (u + w, z1), (u, z1)])
            u += w
        if cap:
            self.quad(mat, [(p[0], p[1], z1) for p in ring1], [(p[0], p[1]) for p in ring1])

    def box(self, mat, cx, cy, z0, sx, sy, h, yaw=0.0, cap_mat=None):
        ring = rect(cx, cy, sx, sy, yaw)
        self.prism(mat, ring, ring, z0, z0 + h, cap=cap_mat is None, u0=(cx + cy) * 0.37)
        if cap_mat is not None:
            self.quad(cap_mat, [(p[0], p[1], z0 + h) for p in ring], [(p[0], p[1]) for p in ring])

    def cone(self, mat, cx, cy, z0, z1, r0, r1, n=8):
        ring0 = [(cx + r0 * math.cos(2 * math.pi * i / n), cy + r0 * math.sin(2 * math.pi * i / n)) for i in range(n)]
        ring1 = [(cx + max(r1, 0.01) * math.cos(2 * math.pi * i / n), cy + max(r1, 0.01) * math.sin(2 * math.pi * i / n))
                 for i in range(n)]
        self.prism(mat, ring0, ring1, z0, z1)

    def blob(self, mat, cx, cy, z, r, rng, n=7):
        """Low-poly tree crown: an irregular octahedron-ish lump."""
        top = (cx, cy, z + r * rng.uniform(0.8, 1.1))
        ring = []
        for i in range(n):
            a = 2 * math.pi * (i + rng.uniform(-0.2, 0.2)) / n
            rr = r * rng.uniform(0.85, 1.15)
            ring.append((cx + rr * math.cos(a), cy + rr * math.sin(a), z + rng.uniform(-0.1, 0.15) * r))
        bottom = (cx, cy, z - r * 0.55)
        for i in range(n):
            a, b = ring[i], ring[(i + 1) % n]
            self.quad(mat, [a, b, top], [(0, 0), (1, 0), (0.5, 1)])
            self.quad(mat, [b, a, bottom], [(0, 0), (1, 0), (0.5, 1)])

    def build(self, mats):
        for mat, (verts, faces, uvs) in self.parts.items():
            me = bpy.data.meshes.new("city_" + mat)
            me.from_pydata(verts, [], faces)
            layer = me.uv_layers.new(name="UVMap")
            flat = [c for puv in uvs for uv in puv for c in uv]
            layer.data.foreach_set("uv", flat)
            me.validate()
            me.update()
            for poly in me.polygons:
                poly.use_smooth = False
            ob = bpy.data.objects.new("city_" + mat, me)
            ob.data.materials.append(mats[mat])
            bpy.context.scene.collection.objects.link(ob)


def rect(cx, cy, sx, sy, yaw):
    c, s = math.cos(yaw), math.sin(yaw)
    out = []
    for dx, dy in ((-0.5, -0.5), (0.5, -0.5), (0.5, 0.5), (-0.5, 0.5)):
        x, y = dx * sx, dy * sy
        out.append((cx + x * c - y * s, cy + x * s + y * c))
    return out
