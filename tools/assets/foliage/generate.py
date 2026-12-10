"""Detailed stylized organic foliage & ground-detail kit for Car Wars arenas (CC0, Blender 5.2.3).
Generates 11 single-material (vertex-colored, 1 draw call per MultiMesh) mobile-friendly GLBs
in `game/assets/generated/foliage/`:
  Trees & bushes: `oak_tree`, `pine_tree`, `bush_green`, `desert_bush`, `joshua_tree`, `planter_bush`
  Ground details: `grass_tuft`, `wildflower_tuft`, `desert_scrub`, `rock_cluster`, `reed_clump`

Uses real branching skeletons + dense opaque faceted leaf/needle clusters (no blobby spheres,
no alpha-scissor overdraw) with per-cluster hue variation and radial/vertical AO in vertex colors.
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


def _vc_mat(name: str = "foliage_vc", roughness: float = 0.88):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    vcol = nt.nodes.new("ShaderNodeVertexColor")
    vcol.layer_name = "Col"
    nt.links.new(vcol.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Specular IOR Level"].default_value = 0.12
    return mat


def _clamp01(v: float) -> float:
    return 0.0 if v < 0.0 else (1.0 if v > 1.0 else v)


def _lerp_col(c0: tuple, c1: tuple, t: float) -> tuple:
    t = _clamp01(t)
    return (
        c0[0] + (c1[0] - c0[0]) * t,
        c0[1] + (c1[1] - c0[1]) * t,
        c0[2] + (c1[2] - c0[2]) * t,
        1.0,
    )


def _tint(col: tuple, dr: float, dg: float, db: float) -> tuple:
    return (_clamp01(col[0] + dr), _clamp01(col[1] + dg), _clamp01(col[2] + db))


def _paint_faces(bm: bmesh.types.BMesh, col_layer, faces, color_fn):
    for f in faces:
        for loop in f.loops:
            loop[col_layer] = color_fn(loop.vert.co, f.normal)


def _finish_mesh(bm: bmesh.types.BMesh, name: str, path: str, budget: int,
                 smooth: bool = True, roughness: float = 0.88,
                 foliage_center: Vector = None, foliage_z_min: float = -1e9,
                 normal_blend: float = 0.0):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = smooth
    if normal_blend > 0.0 and foliage_center is not None:
        # Classic stylized foliage normal transfer: blend local cluster normals toward the
        # outward crown direction so lighting wraps softly across the whole canopy without
        # harsh faceted triangle seams or flat plastic balloon highlights.
        mesh.update()
        loop_normals = []
        for poly in mesh.polygons:
            for li in poly.loop_indices:
                v = mesh.vertices[mesh.loops[li].vertex_index]
                n_loc = v.normal
                if v.co.z >= foliage_z_min:
                    out_dir = v.co - foliage_center
                    if out_dir.length_squared > 1e-4:
                        out_dir.normalize()
                        # Slight upward lift for soft sky-lit canopy readability
                        out_dir = (out_dir + Vector((0.0, 0.0, 0.22))).normalized()
                        n_loc = n_loc.lerp(out_dir, normal_blend).normalized()
                loop_normals.append(n_loc)
        mesh.normals_split_custom_set(loop_normals)
    mesh.materials.append(_vc_mat(f"{name}_vc", roughness))
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    tris = triangle_count(obj)
    if tris > budget:
        raise SystemExit(f"{name}: {tris} triangles > budget {budget}")
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.gltf(
        filepath=path, export_format="GLB", use_selection=True,
        export_apply=True, export_yup=True, export_extras=False,
    )
    print(f"generated {path} ({tris} triangles, 1 material)")


def _add_bark_tube(bm: bmesh.types.BMesh, col_layer, points: list, radii: list,
                   c_crevice: tuple, c_ridge: tuple, segs: int = 10,
                   flute_amp: float = 0.0, flute_freq: int = 5, cap_top: bool = True):
    """Continuous lofted bark tube along a 3D polyline with organic fluted bark ridges (no seams!)."""
    prev_faces = set(bm.faces)
    rings = []
    ring_waves = []
    n_pts = len(points)
    for k, (pt, rad) in enumerate(zip(points, radii)):
        if k == 0:
            tangent = (points[1] - points[0]).normalized()
        elif k == n_pts - 1:
            tangent = (points[-1] - points[-2]).normalized()
        else:
            tangent = (points[k + 1] - points[k - 1]).normalized()
        up_ref = Vector((1, 0, 0)) if abs(tangent.z) > 0.92 else Vector((0, 0, 1))
        side_x = tangent.cross(up_ref).normalized()
        side_y = tangent.cross(side_x).normalized()
        t_along = k / max(n_pts - 1, 1)
        flute = flute_amp * max(0.0, 1.0 - t_along * 1.45) + 0.06
        ring = []
        waves = []
        for i in range(segs):
            ang = (i / segs) * math.tau
            w = math.sin(ang * flute_freq + t_along * 1.4)
            r = rad * (1.0 + flute * w)
            pos = pt + (side_x * math.cos(ang) + side_y * math.sin(ang)) * r
            ring.append(bm.verts.new(pos))
            waves.append(0.5 + 0.5 * w)
        rings.append(ring)
        ring_waves.append(waves)

    vert_shade = {}
    for k in range(n_pts):
        t_z = k / max(n_pts - 1, 1)
        for i in range(segs):
            # Crevices darker, ridges lighter, subtle darkening near ground
            v_shade = _clamp01(ring_waves[k][i] * 0.65 + t_z * 0.35)
            vert_shade[rings[k][i]] = _lerp_col(c_crevice, c_ridge, v_shade)

    for k in range(n_pts - 1):
        a, b = rings[k], rings[k + 1]
        for i in range(segs):
            ni = (i + 1) % segs
            bm.faces.new((a[i], a[ni], b[ni], b[i]))
    if cap_top:
        top_c = bm.verts.new(points[-1])
        vert_shade[top_c] = _lerp_col(c_crevice, c_ridge, 0.5)
        for i in range(segs):
            ni = (i + 1) % segs
            bm.faces.new((rings[-1][i], rings[-1][ni], top_c))

    new_faces = [f for f in bm.faces if f not in prev_faces]
    for f in new_faces:
        for loop in f.loops:
            loop[col_layer] = vert_shade.get(loop.vert, _lerp_col(c_crevice, c_ridge, 0.5))


def _add_leaf_tuft(bm: bmesh.types.BMesh, col_layer, center: Vector, scale: Vector,
                   rot: Matrix, rng: random.Random, c_inner: tuple, c_outer: tuple,
                   crown_center: Vector, crown_radius: float, subdiv: int = 2):
    """High-detail smooth sculpted stylized leaf cluster (subdiv-2 rippled organic bough).
    Combined with custom outward-blended normals for soft painterly canopy lighting."""
    prev_faces = set(bm.faces)
    ret = bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0)
    p1, p2, p3 = rng.uniform(0, math.tau), rng.uniform(0, math.tau), rng.uniform(0, math.tau)
    for v in ret["verts"]:
        d = v.co.normalized()
        lump = (
            0.16 * math.sin(d.x * 4.2 + p1) * math.cos(d.y * 3.8 + p2)
            + 0.11 * math.sin(d.z * 4.6 + p3)
            + 0.06 * math.cos((d.x + d.y) * 6.5 + p2)
        )
        n = 1.0 + lump
        local = Vector((d.x * scale.x * n, d.y * scale.y * n, d.z * scale.z * n))
        v.co = center + (rot @ local)

    new_faces = [f for f in bm.faces if f not in prev_faces]
    bmesh.ops.recalc_face_normals(bm, faces=new_faces)

    h_shift = rng.uniform(-0.025, 0.032)
    c_in = _tint(c_inner, h_shift * 0.4, h_shift, -h_shift * 0.15)
    c_out = _tint(c_outer, h_shift * 0.6, h_shift * 1.0, -h_shift * 0.15)

    def col_fn(co: Vector, _nrm: Vector) -> tuple:
        rel = co - crown_center
        radial = _clamp01(rel.length / max(crown_radius, 0.5))
        height = _clamp01((rel.z + crown_radius * 0.72) / max(crown_radius * 1.55, 0.5))
        t = _clamp01(radial * 0.32 + height * 0.68)
        return _lerp_col(c_in, c_out, t)

    _paint_faces(bm, col_layer, new_faces, col_fn)


def _add_spruce_bough(bm: bmesh.types.BMesh, col_layer, root_pt: Vector, yaw: float,
                      length: float, width: float, thick: float, droop: float,
                      rng: random.Random, c_in: tuple, c_out: tuple):
    """Full, plump 3D drooping spruce bough built from overlapping sculpted needle clusters
    (no flat thin pancakes, no gaps showing bare trunk)."""
    fwd = Vector((math.cos(yaw), math.sin(yaw), 0.0))
    side = Vector((-math.sin(yaw), math.cos(yaw), 0.0))
    up = Vector((0.0, 0.0, 1.0))
    # 3 plump overlapping clusters stepping down & out along the bough + tip tuft
    h_shift = rng.uniform(-0.02, 0.025)
    ci = _tint(c_in, h_shift * 0.3, h_shift, h_shift * 0.2)
    co_col = _tint(c_out, h_shift * 0.4, h_shift * 1.0, h_shift * 0.2)
    for t, w_mul, th_mul, lat in [
        (0.28, 0.85, 0.95, 0.0),
        (0.62, 0.78, 0.80, rng.uniform(-0.08, 0.08)),
        (0.92, 0.52, 0.55, rng.uniform(-0.06, 0.06)),
    ]:
        pos = root_pt + fwd * (length * t) + side * (width * lat) - up * (droop * (t ** 1.1))
        rad = Vector((length * 0.38 * w_mul, width * 0.62 * w_mul, thick * th_mul))
        # Rotate cluster to align with bough yaw and slight downward pitch
        rot = Matrix.Rotation(yaw, 3, 'Z') @ Matrix.Rotation(0.32, 3, 'Y')
        prev_faces = set(bm.faces)
        ret = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0)
        p1, p2 = rng.uniform(0, math.tau), rng.uniform(0, math.tau)
        for v in ret["verts"]:
            d = v.co.normalized()
            n = 1.0 + 0.16 * math.sin(d.x * 4.5 + p1) * math.cos(d.y * 4.2 + p2) + 0.07 * math.sin(d.z * 6.0)
            local = Vector((d.x * rad.x * n, d.y * rad.y * n, d.z * rad.z * n))
            v.co = pos + (rot @ local)
        new_faces = [f for f in bm.faces if f not in prev_faces]
        bmesh.ops.recalc_face_normals(bm, faces=new_faces)

        def col_fn(co: Vector, nrm: Vector, _t=t) -> tuple:
            sun = 0.5 + 0.5 * nrm.z
            return _lerp_col(ci, co_col, _clamp01(_t * 0.58 + sun * 0.42))

        _paint_faces(bm, col_layer, new_faces, col_fn)


def _add_taper_cyl(bm: bmesh.types.BMesh, col_layer, p0: Vector, p1: Vector,
                   r0: float, r1: float, c_bot: tuple, c_top: tuple, segs: int = 8):
    axis = p1 - p0
    length = axis.length
    if length < 1e-4:
        return
    prev_faces = set(bm.faces)
    z_dir = axis.normalized()
    quat = Vector((0, 0, 1)).rotation_difference(z_dir)
    mat = Matrix.Translation((p0 + p1) * 0.5) @ quat.to_matrix().to_4x4()
    bmesh.ops.create_cone(
        bm, cap_ends=True, cap_tris=False, segments=segs,
        radius1=r0, radius2=r1, depth=length, matrix=mat,
    )
    new_faces = [f for f in bm.faces if f not in prev_faces]
    z_min, z_span = min(p0.z, p1.z), max(abs(p1.z - p0.z), 0.2)
    _paint_faces(
        bm, col_layer, new_faces,
        lambda co, _n: _lerp_col(c_bot, c_top, (co.z - z_min) / z_span),
    )


def _add_puff(bm: bmesh.types.BMesh, col_layer, center: Vector, radii: Vector,
              rng: random.Random, c_bot: tuple, c_top: tuple,
              subdiv: int = 1, amp: float = 0.16):
    prev_faces = set(bm.faces)
    ret = bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0)
    p1, p2, p3 = rng.uniform(0, math.tau), rng.uniform(0, math.tau), rng.uniform(0, math.tau)
    for v in ret["verts"]:
        d = v.co.normalized()
        lump = (
            math.sin(d.x * 3.2 + p1) * math.cos(d.y * 2.8 + p2) * 0.55
            + math.sin(d.z * 3.8 + p3) * math.cos((d.x - d.y) * 2.4 + p1) * 0.45
        )
        n = 1.0 + lump * amp
        z_scale = radii.z * (0.86 if d.z < 0.0 else 1.0)
        v.co = Vector((d.x * radii.x * n, d.y * radii.y * n, d.z * z_scale * n)) + center
    new_faces = [f for f in bm.faces if f not in prev_faces]
    bmesh.ops.recalc_face_normals(bm, faces=new_faces)

    def col_fn(co: Vector, nrm: Vector) -> tuple:
        rel_z = (co.z - (center.z - radii.z * 0.85)) / max(radii.z * 1.85, 1e-3)
        sun = 0.5 + 0.5 * nrm.z
        return _lerp_col(c_bot, c_top, _clamp01(rel_z * 0.65 + sun * 0.35))

    _paint_faces(bm, col_layer, new_faces, col_fn)


def _add_blade(bm: bmesh.types.BMesh, col_layer, base: Vector, yaw: float,
               height: float, width: float, bend: float, c_bot: tuple, c_top: tuple):
    prev_faces = set(bm.faces)
    dir_xy = Vector((math.cos(yaw), math.sin(yaw), 0.0))
    side = Vector((-math.sin(yaw), math.cos(yaw), 0.0))
    rows = []
    for t, fwd, hw in [(0.0, 0.0, width * 0.5), (0.36, bend * 0.22, width * 0.42), (0.72, bend * 0.62, width * 0.24)]:
        c = base + dir_xy * fwd + Vector((0, 0, height * t))
        rows.append((
            bm.verts.new(c - side * hw),
            bm.verts.new(c + dir_xy * (hw * 0.35)),
            bm.verts.new(c + side * hw),
        ))
    tip = bm.verts.new(base + dir_xy * bend + Vector((0, 0, height)))
    for i in range(len(rows) - 1):
        a, b = rows[i], rows[i + 1]
        bm.faces.new((a[0], a[1], b[1], b[0]))
        bm.faces.new((a[1], a[2], b[2], b[1]))
    top = rows[-1]
    bm.faces.new((top[0], top[1], tip))
    bm.faces.new((top[1], top[2], tip))
    new_faces = [f for f in bm.faces if f not in prev_faces]
    _paint_faces(
        bm, col_layer, new_faces,
        lambda co, _n: _lerp_col(c_bot, c_top, (co.z - base.z) / max(height, 1e-3)),
    )


def build_oak_tree(rng: random.Random, path: str, budget: int):
    bm = bmesh.new()
    col = bm.loops.layers.color.new("Col")
    bark_d, bark_h = (0.16, 0.11, 0.07), (0.33, 0.23, 0.15)

    # Continuous fluted trunk (seamless from roots to upper fork)
    trunk_pts = [
        Vector((0.0, 0.0, -0.10)),
        Vector((0.02, -0.02, 0.55)),
        Vector((0.06, -0.04, 1.35)),
        Vector((0.04, 0.02, 2.25)),
        Vector((0.08, -0.03, 3.15)),
        Vector((0.06, 0.02, 3.95)),
    ]
    trunk_r = [0.76, 0.52, 0.42, 0.36, 0.30, 0.20]
    _add_bark_tube(bm, col, trunk_pts, trunk_r, bark_d, bark_h, segs=12, flute_amp=0.22, flute_freq=5)

    # 5 organic curved surface roots flowing out of the fluted base
    for i in range(5):
        ang = i * (math.tau / 5.0) + rng.uniform(-0.15, 0.15)
        ca, sa = math.cos(ang), math.sin(ang)
        r_pts = [
            Vector((ca * 0.22, sa * 0.22, 0.72)),
            Vector((ca * 0.62, sa * 0.62, 0.24)),
            Vector((ca * 1.05, sa * 1.05, 0.02)),
            Vector((ca * 1.35, sa * 1.35, -0.10)),
        ]
        _add_bark_tube(bm, col, r_pts, [0.24, 0.18, 0.11, 0.04], bark_d, bark_h, segs=6, flute_amp=0.08)

    # 6 twisted primary boughs + 12 secondary limbs reaching into the crown
    bough_specs = [
        (0.25, 2.65, 2.45, 4.75),
        (1.30, 2.85, 2.35, 5.10),
        (2.38, 2.70, 2.55, 4.65),
        (3.45, 2.95, 2.25, 5.20),
        (4.55, 2.75, 2.40, 4.80),
        (5.55, 3.10, 1.95, 5.55),
    ]
    crown_anchors = [Vector((0.05, 0.0, 6.25)), Vector((0.45, 0.35, 6.55)), Vector((-0.55, -0.30, 6.35))]
    for ang, z0, reach, z_end in bough_specs:
        ca, sa = math.cos(ang), math.sin(ang)
        p0 = Vector((0.05, 0.0, z0))
        p1 = Vector((ca * reach * 0.48, sa * reach * 0.48, z0 + (z_end - z0) * 0.55))
        p2 = Vector((ca * reach, sa * reach, z_end))
        _add_bark_tube(bm, col, [p0, p1, p2], [0.22, 0.15, 0.08], bark_d, bark_h, segs=7)
        crown_anchors.append(p2)
        # 2 secondary forks per bough
        for side_s in (-1.0, 1.0):
            ang2 = ang + side_s * rng.uniform(0.42, 0.72)
            r2 = reach * rng.uniform(0.75, 1.08)
            p_sub = Vector((math.cos(ang2) * r2, math.sin(ang2) * r2, z_end + rng.uniform(0.35, 1.05)))
            _add_bark_tube(bm, col, [p1, p1.lerp(p_sub, 0.55) + Vector((0, 0, 0.25)), p_sub],
                           [0.12, 0.08, 0.04], bark_d, bark_h, segs=5)
            crown_anchors.append(p_sub)

    # Lush, fuller rounded-dome canopy: ~135 sculpted overlapping leaf tufts + soft crown normals
    c_deep = (0.09, 0.23, 0.09)
    c_sun = (0.36, 0.56, 0.20)
    crown_center = Vector((0.0, 0.0, 5.65))
    crown_radius = 3.35
    # Add higher dome anchors so the oak has a classic tall rounded silhouette (not flat umbrella)
    crown_anchors.extend([
        Vector((0.0, 0.0, 7.25)),
        Vector((0.85, 0.55, 6.75)),
        Vector((-0.85, 0.50, 6.70)),
        Vector((0.35, -0.90, 6.65)),
        Vector((-0.45, -0.75, 6.80)),
    ])
    for idx, anchor in enumerate(crown_anchors):
        count = 4 if idx < 8 else 3
        for _ in range(count):
            off = Vector((rng.uniform(-0.92, 0.92), rng.uniform(-0.92, 0.92), rng.uniform(-0.48, 0.68)))
            pos = anchor + off
            if pos.z < 3.65:
                pos.z = 3.65 + rng.uniform(0.0, 0.40)
            s = rng.uniform(0.62, 0.98)
            sc = Vector((s * rng.uniform(0.92, 1.18), s * rng.uniform(0.92, 1.18), s * rng.uniform(0.75, 0.98)))
            rot = Matrix.Rotation(rng.uniform(0, math.tau), 3, 'Z') @ Matrix.Rotation(rng.uniform(-0.35, 0.35), 3, 'X')
            _add_leaf_tuft(bm, col, pos, sc, rot, rng, c_deep, c_sun, crown_center, crown_radius, subdiv=2)

    _finish_mesh(bm, "oak_tree", path, budget, True, 0.88, crown_center, 3.35, 0.68)


def build_pine_tree(rng: random.Random, path: str, budget: int):
    bm = bmesh.new()
    col = bm.loops.layers.color.new("Col")
    bark_d, bark_h = (0.15, 0.10, 0.06), (0.30, 0.19, 0.12)

    # Visible lower trunk + root flare (upper trunk hidden inside dense overlapping spruce boughs)
    trunk_pts = [
        Vector((0.0, 0.0, -0.08)),
        Vector((0.0, 0.0, 0.85)),
        Vector((0.02, -0.01, 2.4)),
        Vector((0.02, 0.0, 5.2)),
        Vector((0.0, 0.0, 8.2)),
    ]
    _add_bark_tube(bm, col, trunk_pts, [0.46, 0.34, 0.25, 0.15, 0.04], bark_d, bark_h, segs=10, flute_amp=0.16, flute_freq=5)
    for i in range(4):
        ang = i * (math.tau / 4.0) + 0.35
        ca, sa = math.cos(ang), math.sin(ang)
        _add_bark_tube(bm, col, [
            Vector((ca * 0.18, sa * 0.18, 0.55)),
            Vector((ca * 0.52, sa * 0.52, 0.15)),
            Vector((ca * 0.88, sa * 0.88, -0.08)),
        ], [0.16, 0.11, 0.04], bark_d, bark_h, segs=5)

    # 9 dense, lush overlapping spruce whorls (high-detail subdiv-2 drooping boughs!)
    c_in = (0.06, 0.18, 0.10)
    c_out = (0.21, 0.42, 0.19)
    whorls = [
        (1.65, 7, 2.35, 1.08, 0.62, 0.65),
        (2.45, 7, 2.12, 1.00, 0.56, 0.58),
        (3.25, 6, 1.88, 0.94, 0.52, 0.52),
        (4.05, 6, 1.64, 0.86, 0.46, 0.45),
        (4.85, 5, 1.40, 0.78, 0.42, 0.38),
        (5.60, 5, 1.16, 0.70, 0.36, 0.30),
        (6.35, 5, 0.90, 0.60, 0.30, 0.22),
        (7.05, 4, 0.66, 0.50, 0.25, 0.15),
        (7.75, 4, 0.42, 0.38, 0.20, 0.08),
    ]
    for w_idx, (z, count, length, width, thick, droop) in enumerate(whorls):
        base_rot = w_idx * 0.68
        for i in range(count):
            ang = base_rot + (i / count) * math.tau + rng.uniform(-0.16, 0.16)
            z_j = z + rng.uniform(-0.10, 0.10)
            l_j = length * rng.uniform(0.88, 1.12)
            w_j = width * rng.uniform(0.90, 1.12)
            _add_spruce_bough(bm, col, Vector((0, 0, z_j)), ang, l_j, w_j, thick, droop, rng, c_in, c_out)

    # Full pointed spruce spire tip
    _add_puff(bm, col, Vector((0.0, 0.0, 8.65)), Vector((0.36, 0.36, 0.68)), rng, c_in, c_out, 1, 0.14)

    _finish_mesh(bm, "pine_tree", path, budget, True, 0.88, Vector((0.0, 0.0, 4.4)), 1.05, 0.62)


def build_bush_green(rng: random.Random, path: str, budget: int):
    bm = bmesh.new()
    col = bm.loops.layers.color.new("Col")
    bark_d, bark_h = (0.18, 0.12, 0.07), (0.31, 0.21, 0.13)
    # Gnarly multi-stem woody interior
    stem_tips = []
    for i in range(7):
        ang = (i / 7.0) * math.tau + rng.uniform(-0.22, 0.22)
        reach = rng.uniform(0.75, 1.22)
        h = rng.uniform(0.70, 1.15)
        p0 = Vector((0, 0, -0.04))
        p1 = Vector((math.cos(ang) * reach * 0.45, math.sin(ang) * reach * 0.45, h * 0.52))
        p2 = Vector((math.cos(ang) * reach, math.sin(ang) * reach, h))
        _add_bark_tube(bm, col, [p0, p1, p2], [0.09, 0.06, 0.03], bark_d, bark_h, segs=5)
        stem_tips.append(p2)
    stem_tips.append(Vector((0.0, 0.0, 1.12)))

    c_deep = (0.09, 0.25, 0.09)
    c_sun = (0.38, 0.58, 0.20)
    center = Vector((0.0, 0.0, 0.72))
    # ~24 high-detail smooth leaf clusters radiating from stems
    for anchor in stem_tips:
        for _ in range(3):
            pos = anchor + Vector((rng.uniform(-0.52, 0.52), rng.uniform(-0.52, 0.52), rng.uniform(-0.25, 0.35)))
            if pos.z < 0.28:
                pos.z = 0.28 + rng.uniform(0.0, 0.22)
            s = rng.uniform(0.36, 0.56)
            sc = Vector((s * rng.uniform(0.9, 1.2), s * rng.uniform(0.9, 1.2), s * rng.uniform(0.75, 1.0)))
            rot = Matrix.Rotation(rng.uniform(0, math.tau), 3, 'Z') @ Matrix.Rotation(rng.uniform(-0.4, 0.4), 3, 'X')
            _add_leaf_tuft(bm, col, pos, sc, rot, rng, c_deep, c_sun, center, 1.65, subdiv=2)

    # Subtle wild berry accents
    berry_d, berry_h = (0.58, 0.12, 0.10), (0.90, 0.26, 0.18)
    for _ in range(5):
        ang = rng.uniform(0, math.tau)
        r = rng.uniform(0.45, 1.05)
        bpos = Vector((math.cos(ang) * r, math.sin(ang) * r, rng.uniform(0.72, 1.18)))
        _add_puff(bm, col, bpos, Vector((0.09, 0.09, 0.08)), rng, berry_d, berry_h, 1, 0.10)

    _finish_mesh(bm, "bush_green", path, budget, True, 0.87, center, 0.20, 0.65)


def build_desert_bush(rng: random.Random, path: str, budget: int):
    bm = bmesh.new()
    col = bm.loops.layers.color.new("Col")
    twig_d, twig_h = (0.22, 0.16, 0.10), (0.38, 0.28, 0.19)
    sage_d, sage_h = (0.24, 0.32, 0.17), (0.54, 0.52, 0.28)
    tips = []
    for i in range(8):
        ang = (i / 8.0) * math.tau + rng.uniform(-0.2, 0.2)
        p0 = Vector((0, 0, -0.02))
        p1 = Vector((math.cos(ang) * 0.45, math.sin(ang) * 0.45, 0.38))
        p2 = Vector((math.cos(ang + 0.18) * rng.uniform(0.78, 1.05), math.sin(ang + 0.18) * rng.uniform(0.78, 1.05), rng.uniform(0.58, 0.88)))
        _add_bark_tube(bm, col, [p0, p1, p2], [0.07, 0.045, 0.02], twig_d, twig_h, segs=5)
        tips.append(p2)
    tips.append(Vector((0.0, 0.0, 0.78)))

    center = Vector((0.0, 0.0, 0.55))
    for anchor in tips:
        for _ in range(4):
            pos = anchor + Vector((rng.uniform(-0.38, 0.38), rng.uniform(-0.38, 0.38), rng.uniform(-0.18, 0.28)))
            if pos.z < 0.24:
                pos.z = 0.24
            s = rng.uniform(0.22, 0.38)
            sc = Vector((s * 1.1, s * 1.1, s * 0.78))
            rot = Matrix.Rotation(rng.uniform(0, math.tau), 3, 'Z')
            _add_leaf_tuft(bm, col, pos, sc, rot, rng, sage_d, sage_h, center, 1.35)

    fl_d, fl_h = (0.78, 0.58, 0.10), (0.98, 0.85, 0.22)
    for _ in range(5):
        ang = rng.uniform(0, math.tau)
        r = rng.uniform(0.25, 0.82)
        _add_puff(bm, col, Vector((math.cos(ang) * r, math.sin(ang) * r, rng.uniform(0.68, 1.02))),
                  Vector((0.10, 0.10, 0.08)), rng, fl_d, fl_h, 1, 0.12)
    _finish_mesh(bm, "desert_bush", path, budget, True, 0.92, center, 0.18, 0.60)


def _add_rosette(bm: bmesh.types.BMesh, col_layer, center: Vector, scale: float, rng: random.Random):
    leaf_d, leaf_h = (0.17, 0.30, 0.12), (0.36, 0.50, 0.22)
    dry_d, dry_h = (0.34, 0.27, 0.16), (0.48, 0.39, 0.24)
    _add_puff(bm, col_layer, center, Vector((0.42, 0.42, 0.35)) * scale, rng, leaf_d, leaf_h, 1, 0.14)
    for ring_z, count, tilt, length, cb, ct in [
        (-0.15, 8, -0.38, 0.55, dry_d, dry_h),
        (0.06, 9, 0.40, 0.82, leaf_d, leaf_h),
        (0.26, 7, 0.86, 0.68, leaf_d, leaf_h),
    ]:
        for i in range(count):
            ang = (i / count) * math.tau + ring_z * 2.1 + rng.uniform(-0.12, 0.12)
            dir_v = Vector((math.cos(ang) * math.cos(tilt), math.sin(ang) * math.cos(tilt), math.sin(tilt)))
            p0 = center + Vector((0, 0, ring_z * scale * 0.45))
            _add_taper_cyl(bm, col_layer, p0, p0 + dir_v * (length * scale), 0.10 * scale, 0.014 * scale, cb, ct, 5)
    _add_puff(
        bm, col_layer, center + Vector((0, 0, 0.56 * scale)),
        Vector((0.20, 0.20, 0.28)) * scale, rng, (0.76, 0.72, 0.54), (0.95, 0.92, 0.78), 1, 0.12,
    )


def build_joshua_tree(rng: random.Random, path: str, budget: int):
    bm = bmesh.new()
    col = bm.loops.layers.color.new("Col")
    bark_d, bark_h = (0.22, 0.17, 0.12), (0.39, 0.31, 0.22)
    _add_bark_tube(bm, col, [
        Vector((0.0, 0.0, -0.08)),
        Vector((0.04, 0.0, 0.95)),
        Vector((0.09, -0.02, 1.85)),
        Vector((0.10, 0.0, 2.55)),
    ], [0.46, 0.34, 0.28, 0.23], bark_d, bark_h, segs=10, flute_amp=0.14, flute_freq=6)
    arms = [
        (Vector((0.08, 0.0, 2.2)), Vector((1.15, 0.35, 3.2)), Vector((1.35, 0.45, 4.5)), 1.05),
        (Vector((0.08, 0.0, 2.0)), Vector((-1.05, -0.45, 3.0)), Vector((-1.25, -0.55, 4.2)), 1.0),
        (Vector((0.08, 0.0, 2.3)), Vector((-0.15, 0.95, 3.5)), Vector((-0.2, 1.15, 4.9)), 1.1),
        (Vector((0.08, 0.0, 1.9)), Vector((0.55, -0.85, 2.85)), Vector((0.72, -1.05, 3.8)), 0.85),
    ]
    for p0, p1, p2, sc in arms:
        _add_bark_tube(bm, col, [p0, p1, p2], [0.21, 0.16, 0.12], bark_d, bark_h, segs=8, flute_amp=0.10)
        _add_rosette(bm, col, p2 + Vector((0, 0, 0.18)), sc, rng)
    _add_rosette(bm, col, Vector((0.1, 0.0, 2.65)), 0.72, rng)
    _finish_mesh(bm, "joshua_tree", path, budget, False, 0.91)


def _add_box(bm: bmesh.types.BMesh, col_layer, center: Vector, size: Vector, c_bot: tuple, c_top: tuple):
    prev_faces = set(bm.faces)
    bmesh.ops.create_cube(
        bm, size=1.0,
        matrix=Matrix.Translation(center) @ Matrix.Diagonal((size.x, size.y, size.z, 1.0)),
    )
    new_faces = [f for f in bm.faces if f not in prev_faces]
    z0 = center.z - size.z * 0.5
    _paint_faces(
        bm, col_layer, new_faces,
        lambda co, _n: _lerp_col(c_bot, c_top, (co.z - z0) / max(size.z, 1e-3)),
    )


def build_planter_bush(rng: random.Random, path: str, budget: int):
    bm = bmesh.new()
    col = bm.loops.layers.color.new("Col")
    _add_box(bm, col, Vector((0, 0, 0.36)), Vector((3.56, 1.36, 0.72)), (0.34, 0.36, 0.40), (0.48, 0.50, 0.54))
    _add_box(bm, col, Vector((0, 0, 0.76)), Vector((3.72, 1.52, 0.12)), (0.46, 0.48, 0.52), (0.58, 0.60, 0.64))
    _add_box(bm, col, Vector((0, 0, 0.80)), Vector((3.24, 1.08, 0.08)), (0.18, 0.13, 0.10), (0.24, 0.18, 0.13))
    c_deep, c_sun = (0.10, 0.27, 0.12), (0.34, 0.55, 0.23)
    center = Vector((0.0, 0.0, 1.15))
    for x in (-1.30, -0.88, -0.44, 0.0, 0.44, 0.88, 1.30):
        for _ in range(4):
            pos = Vector((x + rng.uniform(-0.22, 0.22), rng.uniform(-0.34, 0.34), rng.uniform(1.02, 1.44)))
            s = rng.uniform(0.24, 0.38)
            rot = Matrix.Rotation(rng.uniform(0, math.tau), 3, 'Z')
            _add_leaf_tuft(bm, col, pos, Vector((s, s, s * 0.88)), rot, rng, c_deep, c_sun, center, 1.85)
    for x, y in ((-1.10, 0.28), (-0.42, -0.25), (0.35, 0.28), (1.05, -0.22)):
        _add_puff(bm, col, Vector((x, y, 1.54)), Vector((0.12, 0.12, 0.10)), rng, (0.85, 0.70, 0.18), (0.98, 0.90, 0.42), 1, 0.10)
    _finish_mesh(bm, "planter_bush", path, budget, True, 0.88, center, 0.88, 0.60)


def build_grass_tuft(rng: random.Random, path: str, budget: int):
    bm = bmesh.new()
    col = bm.loops.layers.color.new("Col")
    c_bot, c_top = (0.13, 0.29, 0.10), (0.39, 0.59, 0.21)
    for i in range(15):
        ang = (i / 15.0) * math.tau + rng.uniform(-0.22, 0.22)
        rad = rng.uniform(0.05, 0.58)
        base = Vector((math.cos(ang) * rad, math.sin(ang) * rad, -0.02))
        _add_blade(bm, col, base, ang + rng.uniform(-0.35, 0.35),
                   rng.uniform(0.42, 0.88), rng.uniform(0.11, 0.18), rng.uniform(0.18, 0.42), c_bot, c_top)
    _finish_mesh(bm, "grass_tuft", path, budget, True, 0.88)


def build_wildflower_tuft(rng: random.Random, path: str, budget: int):
    bm = bmesh.new()
    col = bm.loops.layers.color.new("Col")
    c_bot, c_top = (0.13, 0.29, 0.10), (0.35, 0.55, 0.19)
    for i in range(12):
        ang = (i / 12.0) * math.tau + rng.uniform(-0.25, 0.25)
        rad = rng.uniform(0.06, 0.56)
        base = Vector((math.cos(ang) * rad, math.sin(ang) * rad, -0.02))
        _add_blade(bm, col, base, ang, rng.uniform(0.38, 0.72), rng.uniform(0.11, 0.16), rng.uniform(0.18, 0.38), c_bot, c_top)
    palette = [
        ((0.82, 0.64, 0.12), (0.98, 0.86, 0.26)),
        ((0.78, 0.78, 0.76), (0.98, 0.98, 0.94)),
        ((0.52, 0.36, 0.74), (0.76, 0.60, 0.94)),
    ]
    for i in range(6):
        ang = (i / 6.0) * math.tau + rng.uniform(-0.2, 0.2)
        rad = rng.uniform(0.12, 0.48)
        h = rng.uniform(0.55, 0.88)
        p0 = Vector((math.cos(ang) * rad, math.sin(ang) * rad, -0.02))
        p1 = p0 + Vector((math.cos(ang) * 0.12, math.sin(ang) * 0.12, h))
        _add_taper_cyl(bm, col, p0, p1, 0.028, 0.018, c_bot, c_top, 5)
        cb, ct = palette[i % len(palette)]
        _add_puff(bm, col, p1 + Vector((0, 0, 0.04)), Vector((0.13, 0.13, 0.09)), rng, cb, ct, 1, 0.12)
    _finish_mesh(bm, "wildflower_tuft", path, budget, True, 0.86)


def build_desert_scrub(rng: random.Random, path: str, budget: int):
    bm = bmesh.new()
    col = bm.loops.layers.color.new("Col")
    c_bot, c_top = (0.34, 0.28, 0.16), (0.62, 0.52, 0.29)
    for i in range(13):
        ang = (i / 13.0) * math.tau + rng.uniform(-0.25, 0.25)
        rad = rng.uniform(0.05, 0.52)
        base = Vector((math.cos(ang) * rad, math.sin(ang) * rad, -0.02))
        _add_blade(bm, col, base, ang, rng.uniform(0.32, 0.68), rng.uniform(0.09, 0.15), rng.uniform(0.22, 0.46), c_bot, c_top)
    rock_d, rock_h = (0.44, 0.31, 0.21), (0.64, 0.47, 0.32)
    _add_puff(bm, col, Vector((0.36, -0.22, 0.10)), Vector((0.26, 0.22, 0.15)), rng, rock_d, rock_h, 1, 0.18)
    _add_puff(bm, col, Vector((-0.32, 0.28, 0.08)), Vector((0.19, 0.17, 0.12)), rng, rock_d, rock_h, 1, 0.18)
    _finish_mesh(bm, "desert_scrub", path, budget, True, 0.93)


def build_rock_cluster(rng: random.Random, path: str, budget: int):
    bm = bmesh.new()
    col = bm.loops.layers.color.new("Col")
    c_bot, c_top = (0.32, 0.28, 0.24), (0.56, 0.51, 0.45)
    for center, rad in [
        (Vector((0.0, 0.0, 0.32)), Vector((0.88, 0.72, 0.52))),
        (Vector((0.72, 0.32, 0.20)), Vector((0.54, 0.46, 0.34))),
        (Vector((-0.62, -0.28, 0.18)), Vector((0.48, 0.42, 0.30))),
        (Vector((-0.24, 0.66, 0.12)), Vector((0.34, 0.30, 0.22))),
    ]:
        _add_puff(bm, col, center, rad, rng, c_bot, c_top, 1, 0.22)
    _finish_mesh(bm, "rock_cluster", path, budget, False, 0.94)


def build_reed_clump(rng: random.Random, path: str, budget: int):
    bm = bmesh.new()
    col = bm.loops.layers.color.new("Col")
    c_bot, c_top = (0.14, 0.28, 0.12), (0.34, 0.50, 0.20)
    head_d, head_h = (0.24, 0.14, 0.08), (0.36, 0.22, 0.12)
    for i in range(11):
        ang = (i / 11.0) * math.tau + rng.uniform(-0.22, 0.22)
        rad = rng.uniform(0.05, 0.44)
        base = Vector((math.cos(ang) * rad, math.sin(ang) * rad, -0.04))
        _add_blade(bm, col, base, ang, rng.uniform(0.95, 1.55), rng.uniform(0.09, 0.14), rng.uniform(0.20, 0.42), c_bot, c_top)
    for i in range(4):
        ang = i * 1.57 + rng.uniform(-0.3, 0.3)
        rad = rng.uniform(0.08, 0.30)
        h = rng.uniform(1.35, 1.85)
        p0 = Vector((math.cos(ang) * rad, math.sin(ang) * rad, -0.04))
        p1 = p0 + Vector((math.cos(ang) * 0.14, math.sin(ang) * 0.14, h))
        _add_taper_cyl(bm, col, p0, p1, 0.032, 0.018, c_bot, c_top, 5)
        _add_taper_cyl(bm, col, p0.lerp(p1, 0.72), p0.lerp(p1, 0.92), 0.068, 0.062, head_d, head_h, 6)
    _finish_mesh(bm, "reed_clump", path, budget, True, 0.88)


PIECES = {
    "oak_tree": (build_oak_tree, 101, 10000),
    "pine_tree": (build_pine_tree, 102, 14000),
    "bush_green": (build_bush_green, 103, 5000),
    "desert_bush": (build_desert_bush, 104, 4500),
    "joshua_tree": (build_joshua_tree, 105, 3500),
    "planter_bush": (build_planter_bush, 106, 4000),
    "grass_tuft": (build_grass_tuft, 107, 450),
    "wildflower_tuft": (build_wildflower_tuft, 108, 600),
    "desert_scrub": (build_desert_scrub, 109, 500),
    "rock_cluster": (build_rock_cluster, 110, 450),
    "reed_clump": (build_reed_clump, 111, 550),
}


def main():
    out = out_dir()
    only = os.environ.get("CARWARS_ONLY")
    for name, (builder, seed, budget) in PIECES.items():
        if only and name not in only.split(","):
            continue
        reset_scene()
        builder(random.Random(seed), os.path.join(out, f"{name}.glb"), budget)


main()
