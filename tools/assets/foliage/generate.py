"""Stylized organic foliage kit for Car Wars arenas (CC0, Blender 5.2.3).
Generates 6 smooth, lush, mobile-friendly GLBs in `game/assets/generated/foliage/`:
`oak_tree`, `pine_tree`, `bush_green`, `desert_bush`, `joshua_tree`, `planter_bush`.

Run via: ./scripts/build-assets.sh foliage
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

import bmesh
import bpy
from mathutils import Matrix, Vector

from _blender_common import out_dir, reset_scene, triangle_count


def _mat(name: str, rgba: tuple, roughness: float = 0.88):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Specular IOR Level"].default_value = 0.16
    return mat


def _new_mesh_obj(name: str, bm: bmesh.types.BMesh, mat, smooth: bool = True):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = smooth
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def _add_puff(bm: bmesh.types.BMesh, center: Vector, radii: Vector, rng: random.Random,
              subdiv: int = 2, amp: float = 0.12):
    ret = bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0)
    p1 = rng.uniform(0.0, math.tau)
    p2 = rng.uniform(0.0, math.tau)
    p3 = rng.uniform(0.0, math.tau)
    for v in ret["verts"]:
        d = v.co.normalized()
        # Coherent organic lumpiness (smooth rounded boughs, never jagged spikes)
        lump = (
            math.sin(d.x * 3.1 + p1) * math.cos(d.y * 2.7 + p2) * 0.55
            + math.sin(d.z * 3.7 + p3) * math.cos((d.x - d.y) * 2.3 + p1) * 0.45
        )
        n = 1.0 + lump * amp
        # Slightly flatten underside for natural canopy weight
        z_scale = radii.z * (0.86 if d.z < 0.0 else 1.0)
        v.co = Vector((d.x * radii.x * n, d.y * radii.y * n, d.z * z_scale * n)) + center


def _add_taper_cyl(bm: bmesh.types.BMesh, p0: Vector, p1: Vector, r0: float, r1: float, segs: int = 12):
    axis = p1 - p0
    length = axis.length
    if length < 1e-4:
        return
    z_dir = axis.normalized()
    quat = Vector((0, 0, 1)).rotation_difference(z_dir)
    mat = Matrix.Translation((p0 + p1) * 0.5) @ quat.to_matrix().to_4x4()
    bmesh.ops.create_cone(
        bm, cap_ends=True, cap_tris=False, segments=segs,
        radius1=r0, radius2=r1, depth=length, matrix=mat,
    )


def _add_pine_tier(bm: bmesh.types.BMesh, z0: float, z1: float, r0: float, r1: float,
                   rng: random.Random, segs: int = 16, droop: float = 0.28):
    ox, oy = rng.uniform(-0.07, 0.07), rng.uniform(-0.07, 0.07)
    phase = rng.uniform(0.0, math.tau)
    rings = []
    # 3 vertical rings: drooping scalloped rim -> fuller mid -> tapered top
    levels = [(0.0, r0, -droop), (0.48, r0 * 0.62 + r1 * 0.38, 0.0), (1.0, r1, 0.0)]
    for t, rad, dz in levels:
        ring = []
        for i in range(segs):
            ang = (i / segs) * math.tau
            scallop = 1.0 + (0.14 if t < 0.6 else 0.05) * math.sin(ang * (segs // 2) + phase)
            r = rad * scallop
            z = z0 + (z1 - z0) * t + (dz * (0.5 + 0.5 * math.sin(ang * (segs // 2) + phase)) if t == 0.0 else 0.0)
            ring.append(bm.verts.new((ox + math.cos(ang) * r, oy + math.sin(ang) * r, z)))
        rings.append(ring)
    for k in range(len(rings) - 1):
        a, b = rings[k], rings[k + 1]
        for i in range(segs):
            ni = (i + 1) % segs
            bm.faces.new((a[i], a[ni], b[ni], b[i]))
    # Cap underside and top
    bot_c = bm.verts.new((ox, oy, z0 + 0.1))
    top_c = bm.verts.new((ox, oy, z1 + 0.08))
    for i in range(segs):
        ni = (i + 1) % segs
        bm.faces.new((rings[0][ni], rings[0][i], bot_c))
        bm.faces.new((rings[-1][i], rings[-1][ni], top_c))


def _join_and_export(objs, name: str, path: str, budget: int):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    obj.name = name
    tris = triangle_count(obj)
    if tris > budget:
        raise SystemExit(f"{name}: {tris} triangles > budget {budget}")
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=path, export_format="GLB", use_selection=True,
        export_apply=True, export_yup=True, export_extras=False,
    )
    print(f"generated {path} ({tris} triangles)")


def build_oak_tree(rng: random.Random):
    bark = _mat("bark", (0.28, 0.19, 0.12, 1.0), 0.94)
    leaf_dark = _mat("leaf_dark", (0.16, 0.34, 0.14, 1.0), 0.88)
    leaf_mid = _mat("leaf_mid", (0.23, 0.43, 0.17, 1.0), 0.86)
    leaf_hi = _mat("leaf_hi", (0.33, 0.51, 0.20, 1.0), 0.85)
    bm_trunk = bmesh.new()
    # Flared root base + gently curved trunk + 5 boughs
    _add_taper_cyl(bm_trunk, Vector((0, 0, -0.05)), Vector((0.03, -0.02, 0.9)), 0.68, 0.44, 12)
    _add_taper_cyl(bm_trunk, Vector((0.03, -0.02, 0.85)), Vector((0.08, -0.05, 3.2)), 0.44, 0.28, 12)
    branches = [
        (Vector((0.05, -0.03, 2.5)), Vector((1.35, 0.55, 4.3)), 0.22, 0.10),
        (Vector((0.05, -0.03, 2.7)), Vector((-1.25, -0.65, 4.4)), 0.22, 0.10),
        (Vector((0.06, -0.04, 2.85)), Vector((-0.25, 1.25, 4.6)), 0.20, 0.10),
        (Vector((0.06, -0.04, 2.65)), Vector((0.85, -1.15, 4.2)), 0.18, 0.09),
        (Vector((0.07, -0.04, 3.05)), Vector((-0.95, 0.75, 4.8)), 0.17, 0.08),
    ]
    for p0, p1, r0, r1 in branches:
        _add_taper_cyl(bm_trunk, p0, p1, r0, r1, 8)

    bm_d, bm_m, bm_h = bmesh.new(), bmesh.new(), bmesh.new()
    # Lower shadow clusters
    _add_puff(bm_d, Vector((-1.55, -0.85, 4.35)), Vector((1.55, 1.45, 1.15)), rng, 2, 0.14)
    _add_puff(bm_d, Vector((1.45, 0.75, 4.35)), Vector((1.50, 1.40, 1.15)), rng, 2, 0.14)
    _add_puff(bm_d, Vector((0.75, -1.35, 4.25)), Vector((1.35, 1.30, 1.10)), rng, 2, 0.14)
    # Main mid canopy
    _add_puff(bm_m, Vector((0.0, 0.0, 5.25)), Vector((2.35, 2.25, 1.75)), rng, 2, 0.13)
    _add_puff(bm_m, Vector((-1.2, 0.95, 4.85)), Vector((1.45, 1.40, 1.20)), rng, 2, 0.14)
    _add_puff(bm_m, Vector((1.3, -0.65, 4.95)), Vector((1.45, 1.35, 1.20)), rng, 2, 0.14)
    _add_puff(bm_m, Vector((-0.3, 1.45, 4.75)), Vector((1.45, 1.35, 1.15)), rng, 2, 0.14)
    # Sunlit crown highlights
    _add_puff(bm_h, Vector((0.45, 0.55, 6.15)), Vector((1.45, 1.35, 1.10)), rng, 2, 0.13)
    _add_puff(bm_h, Vector((-0.75, -0.35, 5.95)), Vector((1.35, 1.25, 1.05)), rng, 2, 0.13)
    _add_puff(bm_h, Vector((0.15, -0.85, 5.75)), Vector((1.20, 1.15, 0.95)), rng, 2, 0.13)
    return [
        _new_mesh_obj("trunk", bm_trunk, bark, True),
        _new_mesh_obj("canopy_dark", bm_d, leaf_dark, True),
        _new_mesh_obj("canopy_mid", bm_m, leaf_mid, True),
        _new_mesh_obj("canopy_hi", bm_h, leaf_hi, True),
    ]


def build_pine_tree(rng: random.Random):
    bark = _mat("bark", (0.26, 0.17, 0.11, 1.0), 0.95)
    pine_a = _mat("pine_a", (0.12, 0.28, 0.15, 1.0), 0.88)
    pine_b = _mat("pine_b", (0.17, 0.35, 0.18, 1.0), 0.88)
    pine_c = _mat("pine_c", (0.22, 0.41, 0.20, 1.0), 0.86)
    bm_trunk = bmesh.new()
    _add_taper_cyl(bm_trunk, Vector((0, 0, -0.05)), Vector((0, 0, 2.4)), 0.42, 0.22, 12)

    bm_a, bm_b, bm_c = bmesh.new(), bmesh.new(), bmesh.new()
    tiers = [
        (bm_a, 1.55, 3.35, 2.35, 0.95, 0.32),
        (bm_b, 2.65, 4.45, 2.05, 0.78, 0.28),
        (bm_a, 3.75, 5.55, 1.72, 0.62, 0.25),
        (bm_b, 4.85, 6.55, 1.38, 0.45, 0.22),
        (bm_c, 5.85, 7.45, 1.02, 0.28, 0.18),
        (bm_c, 6.75, 8.45, 0.65, 0.04, 0.12),
    ]
    for bm, z0, z1, r0, r1, droop in tiers:
        _add_pine_tier(bm, z0, z1, r0, r1, rng, 16, droop)
    return [
        _new_mesh_obj("trunk", bm_trunk, bark, True),
        _new_mesh_obj("pine_a", bm_a, pine_a, True),
        _new_mesh_obj("pine_b", bm_b, pine_b, True),
        _new_mesh_obj("pine_c", bm_c, pine_c, True),
    ]


def build_bush_green(rng: random.Random):
    leaf_dark = _mat("bush_dark", (0.16, 0.35, 0.14, 1.0), 0.88)
    leaf_mid = _mat("bush_mid", (0.23, 0.44, 0.17, 1.0), 0.87)
    leaf_hi = _mat("bush_hi", (0.33, 0.52, 0.20, 1.0), 0.86)
    bm_d, bm_m, bm_h = bmesh.new(), bmesh.new(), bmesh.new()
    _add_puff(bm_d, Vector((-0.95, 0.35, 0.58)), Vector((0.95, 0.88, 0.68)), rng, 2, 0.14)
    _add_puff(bm_d, Vector((-0.35, -0.82, 0.52)), Vector((0.85, 0.80, 0.62)), rng, 2, 0.14)
    _add_puff(bm_d, Vector((0.82, 0.58, 0.52)), Vector((0.82, 0.78, 0.60)), rng, 2, 0.14)
    _add_puff(bm_m, Vector((0.0, 0.0, 0.82)), Vector((1.22, 1.15, 0.92)), rng, 2, 0.13)
    _add_puff(bm_m, Vector((0.92, -0.32, 0.64)), Vector((0.92, 0.86, 0.72)), rng, 2, 0.14)
    _add_puff(bm_m, Vector((0.18, 0.82, 0.62)), Vector((0.85, 0.80, 0.68)), rng, 2, 0.14)
    _add_puff(bm_h, Vector((-0.25, 0.15, 1.12)), Vector((0.75, 0.72, 0.58)), rng, 2, 0.13)
    _add_puff(bm_h, Vector((0.45, -0.15, 0.98)), Vector((0.68, 0.65, 0.52)), rng, 2, 0.13)
    return [
        _new_mesh_obj("bush_dark", bm_d, leaf_dark, True),
        _new_mesh_obj("bush_mid", bm_m, leaf_mid, True),
        _new_mesh_obj("bush_hi", bm_h, leaf_hi, True),
    ]


def build_desert_bush(rng: random.Random):
    twig = _mat("twig", (0.34, 0.25, 0.17, 1.0), 0.95)
    sage_a = _mat("sage_a", (0.34, 0.42, 0.24, 1.0), 0.92)
    sage_b = _mat("sage_b", (0.47, 0.46, 0.27, 1.0), 0.92)
    bm_t, bm_a, bm_b = bmesh.new(), bmesh.new(), bmesh.new()
    for ang in (0.1, 1.15, 2.2, 3.3, 4.35, 5.4):
        tip = Vector((math.cos(ang) * 0.78, math.sin(ang) * 0.78, 0.72))
        _add_taper_cyl(bm_t, Vector((0, 0, 0.04)), tip, 0.07, 0.025, 7)
    _add_puff(bm_a, Vector((0.0, 0.0, 0.62)), Vector((0.92, 0.88, 0.64)), rng, 2, 0.15)
    _add_puff(bm_a, Vector((-0.68, 0.32, 0.50)), Vector((0.72, 0.68, 0.50)), rng, 2, 0.15)
    _add_puff(bm_a, Vector((-0.32, -0.65, 0.46)), Vector((0.66, 0.62, 0.46)), rng, 2, 0.15)
    _add_puff(bm_b, Vector((0.72, -0.22, 0.50)), Vector((0.74, 0.68, 0.50)), rng, 2, 0.15)
    _add_puff(bm_b, Vector((0.12, 0.68, 0.48)), Vector((0.65, 0.60, 0.46)), rng, 2, 0.15)
    _add_puff(bm_b, Vector((0.15, -0.1, 0.82)), Vector((0.58, 0.55, 0.42)), rng, 2, 0.14)
    return [
        _new_mesh_obj("twigs", bm_t, twig, True),
        _new_mesh_obj("sage_a", bm_a, sage_a, True),
        _new_mesh_obj("sage_b", bm_b, sage_b, True),
    ]


def _add_rosette(bm: bmesh.types.BMesh, center: Vector, scale: float, rng: random.Random):
    _add_puff(bm, center, Vector((0.46, 0.46, 0.38)) * scale, rng, 2, 0.14)
    # Radiating yucca leaf spikes around the rosette
    for ring_z, count, tilt, length in [(0.1, 7, 0.45, 0.72), (0.28, 5, 0.85, 0.62)]:
        for i in range(count):
            ang = (i / count) * math.tau + ring_z * 2.0 + rng.uniform(-0.12, 0.12)
            dir_v = Vector((math.cos(ang) * math.cos(tilt), math.sin(ang) * math.cos(tilt), math.sin(tilt)))
            p0 = center + Vector((0, 0, ring_z * scale * 0.4))
            _add_taper_cyl(bm, p0, p0 + dir_v * (length * scale), 0.11 * scale, 0.015 * scale, 5)


def build_joshua_tree(rng: random.Random):
    bark = _mat("yucca_bark", (0.33, 0.26, 0.19, 1.0), 0.95)
    crown = _mat("yucca_crown", (0.26, 0.39, 0.19, 1.0), 0.88)
    bm_t, bm_c = bmesh.new(), bmesh.new()
    _add_taper_cyl(bm_t, Vector((0, 0, -0.05)), Vector((0.06, 0.0, 1.2)), 0.42, 0.30, 10)
    _add_taper_cyl(bm_t, Vector((0.06, 0.0, 1.15)), Vector((0.1, 0.0, 2.45)), 0.30, 0.23, 10)
    arms = [
        (Vector((0.08, 0.0, 2.2)), Vector((1.15, 0.35, 3.2)), Vector((1.35, 0.45, 4.5)), 1.05),
        (Vector((0.08, 0.0, 2.0)), Vector((-1.05, -0.45, 3.0)), Vector((-1.25, -0.55, 4.2)), 1.0),
        (Vector((0.08, 0.0, 2.3)), Vector((-0.15, 0.95, 3.5)), Vector((-0.2, 1.15, 4.9)), 1.1),
        (Vector((0.08, 0.0, 1.9)), Vector((0.55, -0.85, 2.85)), Vector((0.72, -1.05, 3.8)), 0.85),
    ]
    for p0, p1, p2, sc in arms:
        _add_taper_cyl(bm_t, p0, p1, 0.20, 0.16, 8)
        _add_taper_cyl(bm_t, p1, p2, 0.16, 0.12, 8)
        _add_rosette(bm_c, p2 + Vector((0, 0, 0.18)), sc, rng)
    _add_rosette(bm_c, Vector((0.1, 0.0, 2.65)), 0.72, rng)
    return [_new_mesh_obj("trunk", bm_t, bark, True), _new_mesh_obj("crowns", bm_c, crown, True)]


def build_planter_bush(rng: random.Random):
    concrete = _mat("planter_concrete", (0.48, 0.50, 0.54, 1.0), 0.90)
    soil = _mat("planter_soil", (0.22, 0.17, 0.13, 1.0), 0.96)
    leaf_a = _mat("planter_leaf_a", (0.17, 0.38, 0.20, 1.0), 0.85)
    leaf_b = _mat("planter_leaf_b", (0.25, 0.46, 0.22, 1.0), 0.85)
    bm_box, bm_soil, bm_a, bm_b = bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new()
    bmesh.ops.create_cube(bm_box, size=1.0,
                          matrix=Matrix.Translation((0, 0, 0.4)) @ Matrix.Diagonal((3.6, 1.4, 0.8, 1.0)))
    bmesh.ops.create_cube(bm_soil, size=1.0,
                          matrix=Matrix.Translation((0, 0, 0.78)) @ Matrix.Diagonal((3.2, 1.05, 0.12, 1.0)))
    for x in (-1.15, 0.0, 1.15):
        _add_puff(bm_a, Vector((x, 0.0, 1.20)), Vector((0.68, 0.56, 0.56)), rng, 2, 0.12)
    for x in (-0.62, 0.62):
        _add_puff(bm_b, Vector((x, 0.08, 1.32)), Vector((0.58, 0.50, 0.52)), rng, 2, 0.12)
    return [
        _new_mesh_obj("box", bm_box, concrete, False),
        _new_mesh_obj("soil", bm_soil, soil, False),
        _new_mesh_obj("foliage_a", bm_a, leaf_a, True),
        _new_mesh_obj("foliage_b", bm_b, leaf_b, True),
    ]


PIECES = {
    "oak_tree": (build_oak_tree, 101, 2500),
    "pine_tree": (build_pine_tree, 102, 1800),
    "bush_green": (build_bush_green, 103, 1800),
    "desert_bush": (build_desert_bush, 104, 1500),
    "joshua_tree": (build_joshua_tree, 105, 2200),
    "planter_bush": (build_planter_bush, 106, 1200),
}


def main():
    out = out_dir()
    only = os.environ.get("CARWARS_ONLY")
    for name, (builder, seed, budget) in PIECES.items():
        if only and name not in only.split(","):
            continue
        reset_scene()
        objs = builder(random.Random(seed))
        _join_and_export(objs, name, os.path.join(out, f"{name}.glb"), budget)


main()
