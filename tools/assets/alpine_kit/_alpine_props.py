"""Frost Pass props (T-057): vertex-coloured snowy pines (one material, a few hundred triangles:
hundreds of them stand on the slopes), snow bank, rock, snowman, railway track, crossing sign.
"""
import math

import bmesh
import bpy
from mathutils import Vector

import _mesh_kit as mk

NEEDLE_DARK = (0.030, 0.085, 0.055)
NEEDLE = (0.065, 0.160, 0.095)
SNOW = (0.80, 0.87, 0.95)
SNOW_SHADE = (0.52, 0.64, 0.80)
BARK = (0.13, 0.085, 0.055)


def _vertex_color_material():
    mat = bpy.data.materials.new("snow_pine_vc")
    mat.use_nodes = True
    tree = mat.node_tree
    bsdf = tree.nodes["Principled BSDF"]
    col = tree.nodes.new("ShaderNodeVertexColor")
    col.layer_name = "Col"
    tree.links.new(col.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.9
    return mat


def _pine(rnd, height, radius, tiers, segs):
    bm = bmesh.new()
    layer = bm.loops.layers.color.new("Col")

    def face(verts, cols):
        f = bm.faces.new(verts)
        for loop, c in zip(f.loops, cols):
            loop[layer] = (*c, 1.0)

    foot = [bm.verts.new((0.05 * radius * math.cos(a), 0.05 * radius * math.sin(a), -0.3))
            for a in (k * math.tau / 6 for k in range(6))]
    for v in foot:
        v.co.x *= 1.9
        v.co.y *= 1.9
    top = bm.verts.new((0.0, 0.0, height * 0.5))
    for k in range(6):
        face((foot[k], foot[(k + 1) % 6], top), (BARK, BARK, BARK))
    base = height * 0.13
    for t in range(tiers):
        f = t / tiers
        z0 = base + (height - base) * f                      # tips of this skirt
        z1 = z0 + (height - base) / tiers * 1.75             # its apex, inside the next skirt
        if t == tiers - 1:
            z1 = height
        r = radius * (1.0 - f) ** 0.85 + 0.18
        turn = rnd.uniform(0, math.tau)
        apex = bm.verts.new((0, 0, z1))
        hub = bm.verts.new((0, 0, z0 + (z1 - z0) * 0.3))
        mid, rim = [], []
        for k in range(segs):
            a = turn + math.tau * k / segs
            long = 1.0 if k % 2 == 0 else 0.62
            rr = r * long * rnd.uniform(0.90, 1.08)
            z = z0 - r * (0.10 if k % 2 == 0 else -0.05) + rnd.uniform(-0.06, 0.06)
            rim.append(bm.verts.new((rr * math.cos(a), rr * math.sin(a), z)))
            mr = r * 0.44
            mid.append(bm.verts.new((mr * math.cos(a), mr * math.sin(a), z0 + (z1 - z0) * 0.40)))
        heavy = rnd.uniform(0.75, 1.0)
        shade = tuple(a + (b - a) * heavy for a, b in zip(SNOW_SHADE, SNOW))
        for k in range(segs):
            j = (k + 1) % segs
            face((apex, mid[k], mid[j]), (SNOW, shade, shade))
            tip_k = tip_j = NEEDLE
            face((mid[k], rim[k], rim[j], mid[j]), (shade, tip_k, tip_j, shade))
            face((hub, rim[j], rim[k]), (NEEDLE_DARK, NEEDLE, NEEDLE))
    mesh = bpy.data.meshes.new("pine")
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(_vertex_color_material())
    obj = bpy.data.objects.new("pine", mesh)
    bpy.context.scene.collection.objects.link(obj)
    return [obj]


def snow_pine_a(rnd, mats):
    return _pine(rnd, 10.5, 2.7, 8, 16)


def snow_pine_b(rnd, mats):
    return _pine(rnd, 7.2, 2.5, 6, 16)


def _lump(name, center, radii, rnd, mats, mat, subdiv=3, amp=0.18, flat_z=None):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0)
    ph = [rnd.uniform(0, 6.28) for _ in range(3)]
    for v in bm.verts:
        d = v.co.normalized()
        n = 1.0 + amp * (math.sin(d.x * 3.1 + ph[0]) * math.cos(d.y * 2.7 + ph[1])
                         + 0.5 * math.sin(d.z * 5.0 + ph[2]))
        v.co = Vector((center[i] + d[i] * radii[i] * n for i in range(3)))
        if flat_z is not None:
            v.co.z = max(v.co.z, flat_z)
    return mk.new_object(name, bm, [mat], mats)


def snow_rock(rnd, mats):
    """Boulder pair ~4 m wide with thick snow caps (collider: cylinder r 1.7 m)."""
    p = [_lump("rock", (0, 0, 0.7), (1.8, 1.5, 1.3), rnd, mats, "boulder", 3, 0.22, -0.2),
         _lump("rock", (1.5, 0.7, 0.35), (0.9, 0.8, 0.8), rnd, mats, "boulder", 2, 0.2, -0.2),
         _lump("cap", (0, 0, 1.62), (1.45, 1.2, 0.55), rnd, mats, "snow", 3, 0.12),
         _lump("cap", (1.5, 0.7, 0.95), (0.72, 0.62, 0.3), rnd, mats, "snow", 2, 0.12)]
    return p


def snow_bank(rnd, mats):
    """20 m ploughed bank; the arena side is -Y (foot at y = -2.4). Ends match, so it tiles."""
    length, cols = 20.0, 28
    profile = [(-2.4, -0.1), (-2.1, 0.7), (-1.6, 2.0), (-0.9, 3.0), (0.2, 3.5), (2.0, 3.2),
               (4.5, 1.6), (7.0, -0.2)]
    ph = [rnd.uniform(0, 6.28) for _ in range(4)]
    bm = bmesh.new()
    grid = []
    for c in range(cols + 1):
        u = c / cols
        w = math.tau * u
        h = 1.0 + 0.10 * math.sin(w + ph[0]) + 0.07 * math.sin(3 * w + ph[1])
        dy = 0.22 * math.sin(2 * w + ph[2]) + 0.12 * math.sin(5 * w + ph[3])
        grid.append([bm.verts.new((-length / 2 + length * u, y + (dy if 0 < k < 7 else 0.0),
                                   z * h if z > 0 else z)) for k, (y, z) in enumerate(profile)])
    for a, b in zip(grid, grid[1:]):
        for k in range(len(profile) - 1):
            bm.faces.new((a[k], b[k], b[k + 1], a[k + 1]))
    p = [mk.new_object("bank", bm, ["snow"], mats)]
    for x in (-7.5, 2.5):                                     # red / white snow poles
        for k in range(4):
            p.append(mk.cylinder("pole", (x, -1.0, 2.9 + k * 0.5), 0.06, 0.5, mats,
                                 "paint_red" if k % 2 else "trim_white", "Z", 8))
    return p


def snowman(rnd, mats):
    p = [_lump("ball", (0, 0, 0.62), (0.75, 0.75, 0.68), rnd, mats, "snow", 2, 0.03),
         _lump("ball", (0, 0, 1.6), (0.54, 0.54, 0.5), rnd, mats, "snow", 2, 0.03),
         _lump("ball", (0, 0, 2.32), (0.37, 0.37, 0.35), rnd, mats, "snow", 2, 0.02)]
    p.append(mk.tube("nose", (0, -0.33, 2.32), (0, -0.72, 2.28), 0.05, mats, "paint_orange", 8))
    for sx in (-1, 1):
        p.append(mk.box("eye", (sx * 0.13, -0.33, 2.44), (0.07, 0.07, 0.07), mats, "trim_black"))
        p.append(mk.tube("arm", (sx * 0.45, 0, 1.7), (sx * 1.15, -0.1, 2.15), 0.035, mats,
                         "wood", 6))
    for k in range(3):
        p.append(mk.box("button", (0, -0.53, 1.38 + k * 0.2), (0.08, 0.08, 0.08), mats,
                        "trim_black"))
    p.append(mk.cylinder("scarf", (0, 0, 2.02), 0.39, 0.15, mats, "paint_red", "Z", 16))
    p.append(mk.box("scarf_end", (0.2, -0.42, 1.78), (0.16, 0.06, 0.5), mats, "paint_red"))
    p.append(mk.cylinder("brim", (0, 0, 2.6), 0.42, 0.05, mats, "trim_black", "Z", 16))
    p.append(mk.cylinder("hat", (0, 0, 2.84), 0.27, 0.45, mats, "trim_black", "Z", 16))
    return p


def rail_track(rnd, mats):
    """20 m of track along Y, low enough to drive over (nothing above 0.13 m, no collider)."""
    bm = bmesh.new()
    prof = [(-2.3, -0.02), (-1.7, 0.05), (1.7, 0.05), (2.3, -0.02)]
    a = [bm.verts.new((x, -10.0, z)) for x, z in prof]
    b = [bm.verts.new((x, 10.0, z)) for x, z in prof]
    for k in range(3):
        bm.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
    p = [mk.new_object("ballast", bm, ["ballast"], mats)]
    for k in range(25):
        p.append(mk.box("sleeper", (rnd.uniform(-0.04, 0.04), -9.6 + k * 0.8, 0.055),
                        (2.7, 0.26, 0.06), mats, "wood"))
    for sx in (-1, 1):
        p.append(mk.box("rail", (sx * 0.8, 0, 0.10), (0.09, 20.0, 0.06), mats, "galv"))
        p.append(mk.box("drift", (sx * 1.95, 0, 0.035), (0.5, 20.0, 0.05), mats, "snow", 0.02))
    return p


def crossing_signal(rnd, mats):
    """Level-crossing post facing -Y: St Andrew's cross and two lamps (lit by T-058)."""
    p = [mk.cylinder("post", (0, 0, 1.9), 0.07, 3.8, mats, "galv", "Z", 10),
         mk.cylinder("foot", (0, 0, 0.15), 0.28, 0.4, mats, "concrete", "Z", 12),
         mk.box("board", (0, -0.1, 2.45), (1.15, 0.06, 0.42), mats, "trim_black", 0.02)]
    for sx in (-1, 1):
        p.append(mk.box("cross", (0, -0.1 - 0.03 * sx, 3.35), (1.6, 0.04, 0.22), mats,
                        "trim_white", rot=(0.0, sx * 0.62, 0.0)))
        for e in (-1, 1):
            p.append(mk.box("cross_tip", (e * 0.60, -0.1 - 0.03 * sx - 0.02,
                                          3.35 - e * sx * 0.43),
                            (0.34, 0.03, 0.225), mats, "paint_red", rot=(0.0, sx * 0.62, 0.0)))
        p.append(mk.cylinder("lamp", (sx * 0.34, -0.16, 2.45), 0.15, 0.08, mats, "taillight",
                             "Y", 16))
        p.append(mk.cylinder("hood", (sx * 0.34, -0.13, 2.45), 0.18, 0.06, mats, "rim_dark",
                             "Y", 16))
    p.append(mk.box("cap", (0, 0, 3.84), (0.24, 0.24, 0.1), mats, "snow", 0.03))
    return p
