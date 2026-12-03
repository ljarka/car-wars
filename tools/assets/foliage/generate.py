"""Stylized low-poly foliage kit for Car Wars arenas (CC0, Blender 5.2.3).
Generates 6 mobile-friendly solid low-poly GLBs in `game/assets/generated/foliage/`:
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
    bsdf.inputs["Specular IOR Level"].default_value = 0.18
    return mat


def _new_mesh_obj(name: str, bm: bmesh.types.BMesh, mat):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = False
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def _add_puff(bm: bmesh.types.BMesh, center: Vector, radii: Vector, rng: random.Random,
              subdiv: int = 1, jitter: float = 0.14):
    ret = bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0)
    verts = ret["verts"]
    for v in verts:
        n = 1.0 + rng.uniform(-jitter, jitter)
        v.co = Vector((v.co.x * radii.x * n, v.co.y * radii.y * n, v.co.z * radii.z * n)) + center


def _add_taper_cyl(bm: bmesh.types.BMesh, p0: Vector, p1: Vector, r0: float, r1: float, segs: int = 7):
    axis = p1 - p0
    length = axis.length
    if length < 1e-4:
        return
    z_dir = axis.normalized()
    up = Vector((0, 0, 1))
    quat = up.rotation_difference(z_dir)
    mat = Matrix.Translation((p0 + p1) * 0.5) @ quat.to_matrix().to_4x4()
    bmesh.ops.create_cone(
        bm, cap_ends=True, cap_tris=False, segments=segs,
        radius1=r0, radius2=r1, depth=length, matrix=mat,
    )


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
    leaf_a = _mat("leaf_a", (0.22, 0.42, 0.17, 1.0), 0.86)
    leaf_b = _mat("leaf_b", (0.31, 0.49, 0.19, 1.0), 0.86)
    bm_trunk = bmesh.new()
    _add_taper_cyl(bm_trunk, Vector((0, 0, 0)), Vector((0.08, -0.05, 3.1)), 0.48, 0.28, 7)
    _add_taper_cyl(bm_trunk, Vector((0.05, -0.03, 2.5)), Vector((1.25, 0.55, 4.3)), 0.22, 0.12, 6)
    _add_taper_cyl(bm_trunk, Vector((0.05, -0.03, 2.7)), Vector((-1.15, -0.6, 4.4)), 0.22, 0.12, 6)
    _add_taper_cyl(bm_trunk, Vector((0.06, -0.04, 2.9)), Vector((-0.2, 1.15, 4.6)), 0.20, 0.11, 6)

    bm_a, bm_b = bmesh.new(), bmesh.new()
    _add_puff(bm_a, Vector((0.0, 0.0, 5.4)), Vector((2.5, 2.4, 1.9)), rng, 2, 0.12)
    _add_puff(bm_a, Vector((-1.5, -0.8, 4.5)), Vector((1.65, 1.55, 1.3)), rng, 1, 0.14)
    _add_puff(bm_a, Vector((1.4, 0.9, 4.6)), Vector((1.6, 1.5, 1.3)), rng, 1, 0.14)
    _add_puff(bm_b, Vector((1.2, -1.0, 5.2)), Vector((1.55, 1.5, 1.3)), rng, 1, 0.14)
    _add_puff(bm_b, Vector((-0.6, 1.3, 5.5)), Vector((1.7, 1.55, 1.35)), rng, 1, 0.14)
    return [_new_mesh_obj("trunk", bm_trunk, bark),
            _new_mesh_obj("canopy_a", bm_a, leaf_a),
            _new_mesh_obj("canopy_b", bm_b, leaf_b)]


def build_pine_tree(rng: random.Random):
    bark = _mat("bark", (0.26, 0.17, 0.11, 1.0), 0.95)
    pine_a = _mat("pine_a", (0.14, 0.31, 0.16, 1.0), 0.88)
    pine_b = _mat("pine_b", (0.19, 0.37, 0.19, 1.0), 0.88)
    bm_trunk = bmesh.new()
    _add_taper_cyl(bm_trunk, Vector((0, 0, 0)), Vector((0, 0, 2.2)), 0.34, 0.22, 7)

    bm_a, bm_b = bmesh.new(), bmesh.new()
    tiers = [
        (bm_a, 1.6, 3.8, 2.3, 0.45),
        (bm_b, 3.2, 5.4, 1.9, 0.35),
        (bm_a, 4.7, 6.9, 1.45, 0.25),
        (bm_b, 6.2, 8.4, 0.95, 0.04),
    ]
    for bm, z0, z1, r0, r1 in tiers:
        _add_taper_cyl(bm, Vector((rng.uniform(-0.08, 0.08), rng.uniform(-0.08, 0.08), z0)),
                       Vector((0, 0, z1)), r0, r1, 8)
    return [_new_mesh_obj("trunk", bm_trunk, bark),
            _new_mesh_obj("pine_a", bm_a, pine_a),
            _new_mesh_obj("pine_b", bm_b, pine_b)]


def build_bush_green(rng: random.Random):
    leaf_a = _mat("bush_a", (0.20, 0.41, 0.16, 1.0), 0.88)
    leaf_b = _mat("bush_b", (0.30, 0.48, 0.18, 1.0), 0.88)
    bm_a, bm_b = bmesh.new(), bmesh.new()
    _add_puff(bm_a, Vector((0.0, 0.0, 0.85)), Vector((1.25, 1.15, 0.95)), rng, 1, 0.16)
    _add_puff(bm_a, Vector((-0.95, 0.35, 0.65)), Vector((0.95, 0.9, 0.72)), rng, 1, 0.16)
    _add_puff(bm_b, Vector((0.95, -0.25, 0.68)), Vector((0.92, 0.88, 0.75)), rng, 1, 0.16)
    _add_puff(bm_b, Vector((0.2, 0.82, 0.58)), Vector((0.82, 0.78, 0.65)), rng, 1, 0.16)
    _add_puff(bm_a, Vector((-0.3, -0.78, 0.55)), Vector((0.82, 0.78, 0.62)), rng, 1, 0.16)
    return [_new_mesh_obj("bush_a", bm_a, leaf_a), _new_mesh_obj("bush_b", bm_b, leaf_b)]


def build_desert_bush(rng: random.Random):
    twig = _mat("twig", (0.34, 0.25, 0.17, 1.0), 0.95)
    sage_a = _mat("sage_a", (0.36, 0.43, 0.25, 1.0), 0.92)
    sage_b = _mat("sage_b", (0.48, 0.46, 0.27, 1.0), 0.92)
    bm_t, bm_a, bm_b = bmesh.new(), bmesh.new(), bmesh.new()
    for ang in (0.2, 1.7, 3.1, 4.7):
        tip = Vector((math.cos(ang) * 0.75, math.sin(ang) * 0.75, 0.75))
        _add_taper_cyl(bm_t, Vector((0, 0, 0.05)), tip, 0.08, 0.03, 5)
    _add_puff(bm_a, Vector((0.0, 0.0, 0.62)), Vector((0.95, 0.9, 0.65)), rng, 1, 0.18)
    _add_puff(bm_a, Vector((-0.68, 0.32, 0.52)), Vector((0.72, 0.68, 0.52)), rng, 1, 0.18)
    _add_puff(bm_b, Vector((0.72, -0.22, 0.50)), Vector((0.75, 0.68, 0.50)), rng, 1, 0.18)
    _add_puff(bm_b, Vector((0.1, 0.68, 0.45)), Vector((0.62, 0.58, 0.45)), rng, 1, 0.18)
    return [_new_mesh_obj("twigs", bm_t, twig),
            _new_mesh_obj("sage_a", bm_a, sage_a),
            _new_mesh_obj("sage_b", bm_b, sage_b)]


def build_joshua_tree(rng: random.Random):
    bark = _mat("yucca_bark", (0.33, 0.26, 0.19, 1.0), 0.95)
    crown = _mat("yucca_crown", (0.27, 0.38, 0.19, 1.0), 0.88)
    bm_t, bm_c = bmesh.new(), bmesh.new()
    _add_taper_cyl(bm_t, Vector((0, 0, 0)), Vector((0.1, 0.0, 2.4)), 0.34, 0.24, 7)
    arms = [
        (Vector((0.08, 0.0, 2.2)), Vector((1.15, 0.35, 3.2)), Vector((1.35, 0.45, 4.5))),
        (Vector((0.08, 0.0, 2.0)), Vector((-1.05, -0.45, 3.0)), Vector((-1.25, -0.55, 4.2))),
        (Vector((0.08, 0.0, 2.3)), Vector((-0.15, 0.95, 3.5)), Vector((-0.2, 1.15, 4.9))),
    ]
    for p0, p1, p2 in arms:
        _add_taper_cyl(bm_t, p0, p1, 0.20, 0.16, 6)
        _add_taper_cyl(bm_t, p1, p2, 0.16, 0.12, 6)
        _add_puff(bm_c, p2 + Vector((0, 0, 0.25)), Vector((0.68, 0.68, 0.58)), rng, 1, 0.22)
    _add_puff(bm_c, Vector((0.1, 0.0, 2.65)), Vector((0.45, 0.45, 0.38)), rng, 1, 0.2)
    return [_new_mesh_obj("trunk", bm_t, bark), _new_mesh_obj("crowns", bm_c, crown)]


def build_planter_bush(rng: random.Random):
    concrete = _mat("planter_concrete", (0.48, 0.50, 0.54, 1.0), 0.90)
    soil = _mat("planter_soil", (0.22, 0.17, 0.13, 1.0), 0.96)
    leaf = _mat("planter_leaf", (0.18, 0.39, 0.21, 1.0), 0.85)
    bm_box, bm_soil, bm_leaf = bmesh.new(), bmesh.new(), bmesh.new()
    bmesh.ops.create_cube(bm_box, size=1.0,
                          matrix=Matrix.Translation((0, 0, 0.4)) @ Matrix.Diagonal((3.6, 1.4, 0.8, 1.0)))
    bmesh.ops.create_cube(bm_soil, size=1.0,
                          matrix=Matrix.Translation((0, 0, 0.78)) @ Matrix.Diagonal((3.2, 1.05, 0.12, 1.0)))
    for x in (-1.05, 0.0, 1.05):
        _add_puff(bm_leaf, Vector((x, 0.0, 1.25)), Vector((0.66, 0.56, 0.58)), rng, 1, 0.14)
    return [_new_mesh_obj("box", bm_box, concrete),
            _new_mesh_obj("soil", bm_soil, soil),
            _new_mesh_obj("foliage", bm_leaf, leaf)]


PIECES = {
    "oak_tree": (build_oak_tree, 101, 1500),
    "pine_tree": (build_pine_tree, 102, 800),
    "bush_green": (build_bush_green, 103, 800),
    "desert_bush": (build_desert_bush, 104, 800),
    "joshua_tree": (build_joshua_tree, 105, 1000),
    "planter_bush": (build_planter_bush, 106, 800),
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
