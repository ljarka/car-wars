"""Paradise Island rocks (T-060): volcanic boulder, drive-through arch, limestone sea stack with
jungle on top. Material `island_rock` is mapped on import to `assets/look/island_rock.tres`.
"""
import math

import bmesh
import bpy
from mathutils import Vector, noise

import _mesh_kit as mk
from _flora import LEAF, LEAF_DARK, LEAF_TIP, Painter, mix


def _object(bm, name):
    mat = bpy.data.materials.new("island_rock")
    mat.use_nodes = True
    mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.2, 0.18, 0.16, 1)
    mesh = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def _decimate(obj, target):
    mod = obj.modifiers.new("dec", "DECIMATE")
    mod.ratio = min(1.0, target / mk.triangle_count(obj))
    mk.apply_modifiers(obj)


def _fractal(p, seed, octaves=4):
    return noise.fractal(p + Vector((seed * 7.3, seed * 3.1, seed * 5.7)), 0.9, 2.1, octaves)


def _boulder(center, size, seed, rough=0.30, subdiv=4):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0)
    for v in bm.verts:
        n = v.co.normalized()
        cell = noise.voronoi(n * 1.5 + Vector((seed, 0, 0)))[0]
        r = 0.84 + rough * _fractal(n * 1.3, seed) + 0.30 * (cell[1] - cell[0])
        v.co = Vector((n.x * size[0], n.y * size[1], n.z * size[2])) * r + Vector(center)
    return bm


def shore_rock(_rnd, _mats):
    parts = [_object(_boulder((0, 0, 0.75), (1.9, 1.5, 1.45), 3), "a"),
             _object(_boulder((1.7, 0.7, 0.25), (1.0, 0.85, 0.75), 5, subdiv=3), "b"),
             _object(_boulder((-1.3, -1.1, 0.15), (0.85, 0.75, 0.6), 8, subdiv=3), "c")]
    obj = mk.join(parts, "shore_rock")
    _decimate(obj, 900)
    return [obj]


def rock_arch(_rnd, _mats):
    """Natural arch across X: two legs at x = +-6.2, about 9 m clear, 5.6 m high inside."""
    bm = bmesh.new()
    rings, segs = 40, 22
    prev = None
    for k in range(rings + 1):
        t = k / rings
        a = math.pi * t
        c = Vector((6.4 * math.copysign(abs(math.cos(a)) ** 0.72, math.cos(a)), 0.5 * math.sin(3 * a),
                    7.0 * math.sin(a) ** 0.62 - 0.8))
        tangent = Vector((-math.sin(a), 0, math.cos(a) * 0.9 + 1e-3)).normalized()
        nrm = Vector((tangent.z, 0, -tangent.x))
        leg = abs(math.cos(a)) ** 2.0
        ring = []
        for s in range(segs):
            b = math.tau * s / segs
            r_in = 1.15 + 0.45 * leg
            r_y = 1.55 + 1.15 * leg
            p = c + nrm * math.cos(b) * r_in + Vector((0, 1, 0)) * math.sin(b) * r_y
            n = (p - c).normalized()
            cell = noise.voronoi(p * 0.42)[0]
            p = p + n * (0.55 * _fractal(p * 0.33, 4) + 0.50 * (cell[1] - cell[0]) - 0.1)
            ring.append(bm.verts.new(p))
        if prev:
            for s in range(segs):
                j = (s + 1) % segs
                bm.faces.new((prev[s], prev[j], ring[j], ring[s]))
        prev = ring
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj = _object(bm, "rock_arch")
    _decimate(obj, 1900)
    return [obj]


def _canopy(paint, at, radius, rnd):
    """Tree crown from a distance: a lumpy green dome."""
    segs, rows = 9, 4
    tone = rnd.uniform(0.35, 1.0)
    seed = rnd.uniform(0, 50)
    prev = None
    for i in range(rows + 1):
        phi = (i / rows) * math.pi * 0.62
        ring = []
        for s in range(segs):
            a = math.tau * s / segs
            d = Vector((math.sin(phi) * math.cos(a), math.sin(phi) * math.sin(a), math.cos(phi) * 0.85))
            ring.append(at + d * radius * (1.0 + 0.28 * _fractal(d * 1.7, seed, 2)))
        col = mix(mix(LEAF, LEAF_TIP, 0.55 * tone), LEAF_DARK, (i / rows) ** 1.2)
        if prev:
            for s in range(segs):
                j = (s + 1) % segs
                paint.face((prev[0][s], ring[s], ring[j], prev[0][j]), (prev[1], col, col, prev[1]), (0.0,) * 4)
        prev = (ring, col)


def _stack(rnd, seed, radius, height, crowns, tris):
    bm = bmesh.new()
    rows, segs = 34, 40
    profile = []
    prev = None
    for i in range(rows + 1):
        t = i / rows
        z = height * t - 3.0 * (1 - t)
        base = radius * (0.80 + 0.22 * math.sin(math.pi * min(1.0, t * 1.15 + 0.12)))
        if 1.0 > z > -1.0:                                     # wave-cut notch at the waterline
            base *= 0.80 + 0.20 * abs(z)
        if t > 0.78:
            base *= math.sqrt(max(0.0, 1.0 - ((t - 0.78) / 0.23) ** 2)) * 0.94 + 0.04
        ring = []
        for s in range(segs):
            a = math.tau * s / segs
            d = Vector((math.cos(a), math.sin(a), 0))
            p = d * base + Vector((0, 0, z))
            flute = noise.fractal(Vector((d.x * 2.6 + seed, d.y * 2.6, z * 0.05)), 0.8, 2.1, 4)
            lump = _fractal(p * (0.9 / radius) * 1.6, seed)
            ring.append(bm.verts.new(Vector((0, 0, z)) + d * base * (1.0 + 0.24 * flute + 0.20 * lump)))
        profile.append((z, base))
        if prev:
            for s in range(segs):
                j = (s + 1) % segs
                bm.faces.new((prev[s], prev[j], ring[j], ring[s]))
        prev = ring
    bm.faces.new(prev)
    rock = _object(bm, "stack")
    _decimate(rock, tris)
    paint = Painter()
    bvh_pts = [rock.matrix_world @ v.co for v in rock.data.vertices]
    for _ in range(crowns):
        a = rnd.uniform(0, math.tau)
        t = rnd.choice((rnd.uniform(0.86, 1.0), rnd.uniform(0.80, 1.0), rnd.uniform(0.35, 0.85)))
        z = height * t
        base = min(profile, key=lambda q: abs(q[0] - z))[1]
        want = Vector((math.cos(a) * base, math.sin(a) * base, z)) * 1.0
        if t > 0.86:
            want = Vector((math.cos(a) * base * rnd.uniform(0, 1), math.sin(a) * base * rnd.uniform(0, 1), z))
        near = min(bvh_pts, key=lambda p: (p - want).length_squared)
        _canopy(paint, near, radius * rnd.uniform(0.17, 0.30) * (1.0 if t > 0.8 else 0.6), rnd)
    return [rock] + paint.finish("canopy", merge=0.0)


def sea_stack_a(rnd, _mats):
    return _stack(rnd, 11, 11.0, 34.0, 26, 1300)


def sea_stack_b(rnd, _mats):
    return _stack(rnd, 23, 15.0, 22.0, 30, 1300)
