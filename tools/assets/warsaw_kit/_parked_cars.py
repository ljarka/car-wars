"""High-detail sculpted European parked cars for Warsaw Bemowo (CC0, Blender 5.2.3).
Built at real-world metres (`scale = 1.0`) with smooth curved bodywork, properly sloped flush
windshields/rear glass, recessed grilles, mirrors, 5-spoke alloy wheels, and Polish EU plates.
Batched via `SceneryBatcher` MultiMesh.
"""
import math
import bmesh
import bpy
from mathutils import Matrix, Vector

import _mesh_kit as mk


def _sculpted_loft(name: str, stations: list, mat, smooth: bool = True, subsurf: int = 1):
    """Lofts a symmetric car shell along Blender Y (front = -Y, rear = +Y).
    Each station: (y, [(x_half, z), ...]) ordered from bottom-outer to top-outer (mirrored across X=0).
    """
    bm = bmesh.new()
    rings = []
    for y, profile in stations:
        # Build full closed symmetric ring: right side bottom->top, then left side top->bottom
        pts = [(x, y, z) for (x, z) in profile] + [(-x, y, z) for (x, z) in reversed(profile)]
        rings.append([bm.verts.new(p) for p in pts])
    n = len(rings[0])
    for k in range(len(rings) - 1):
        a, b = rings[k], rings[k + 1]
        for i in range(n):
            ni = (i + 1) % n
            bm.faces.new((a[i], a[ni], b[ni], b[i]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = smooth
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    if subsurf > 0:
        mod = obj.modifiers.new("Subsurf", "SUBSURF")
        mod.levels = subsurf
        mod.render_levels = subsurf
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=mod.name)
    return obj


def _quad_glass(name: str, p0: tuple, p1: tuple, w0: float, w1: float, mat):
    """Clean sloped glass sheet (windshield or rear window) flush between beltline and roof."""
    bm = bmesh.new()
    y0, z0 = p0
    y1, z1 = p1
    # Slight outward bow at centre for realistic curved automotive glass
    ym, zm = (y0 + y1) * 0.5, (z0 + z1) * 0.5
    bow = -0.04 if y0 < y1 else 0.04
    r0 = [bm.verts.new((-w0, y0, z0)), bm.verts.new((0.0, y0 + bow * 0.6, z0)), bm.verts.new((w0, y0, z0))]
    rm = [bm.verts.new((-(w0 + w1) * 0.5, ym, zm)), bm.verts.new((0.0, ym + bow, zm + 0.015)), bm.verts.new(((w0 + w1) * 0.5, ym, zm))]
    r1 = [bm.verts.new((-w1, y1, z1)), bm.verts.new((0.0, y1 + bow * 0.5, z1)), bm.verts.new((w1, y1, z1))]
    for a, b in ((r0, rm), (rm, r1)):
        for i in range(2):
            bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = True
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def _side_window(name: str, y0: float, y1: float, y2: float, y3: float,
                 w_bot: float, z_bot: float, w_top: float, z_top: float, mat):
    """Flush sloped side greenhouse glass strip on both sides (L/R) of the cabin."""
    bm = bmesh.new()
    for sx in (-1.0, 1.0):
        vb0 = bm.verts.new((sx * w_bot, y0, z_bot))
        vb1 = bm.verts.new((sx * w_bot, y3, z_bot))
        vt1 = bm.verts.new((sx * w_top, y2, z_top))
        vt0 = bm.verts.new((sx * w_top, y1, z_top))
        if sx > 0:
            bm.faces.new((vb0, vb1, vt1, vt0))
        else:
            bm.faces.new((vb0, vt0, vt1, vb1))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = True
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def _wheel(name: str, cx: float, cy: float, radius: float, width: float, mats: dict) -> list:
    parts = []
    sign = 1.0 if cx > 0.0 else -1.0
    parts.append(mk.cylinder(
        f"{name}_tyre", (cx, cy, radius), radius, width, mats, "car_tire", axis="X", segments=22, bevel_w=0.025,
    ))
    parts.append(mk.cylinder(
        f"{name}_rim", (cx + sign * 0.008, cy, radius), radius * 0.64, width * 1.02,
        mats, "car_alloy", axis="X", segments=18,
    ))
    parts.append(mk.cylinder(
        f"{name}_inner", (cx + sign * 0.012, cy, radius), radius * 0.50, width * 1.04,
        mats, "car_trim", axis="X", segments=14,
    ))
    # 5 crisp alloy spokes
    for i in range(5):
        ang = i * (math.tau / 5.0)
        dy = math.cos(ang) * radius * 0.27
        dz = math.sin(ang) * radius * 0.27
        parts.append(mk.box(
            f"{name}_sp{i}", (cx + sign * (width * 0.51), cy + dy, radius + dz),
            (0.03, radius * 0.54, 0.055), mats, "car_alloy", rot=(ang, 0.0, 0.0),
        ))
    parts.append(mk.cylinder(
        f"{name}_cap", (cx + sign * 0.016, cy, radius), radius * 0.16, width * 1.06,
        mats, "car_alloy", axis="X", segments=12,
    ))
    return parts


def _pillar(name: str, y_bot: float, y_top: float, w_bot: float, z_bot: float,
            w_top: float, z_top: float, thick: float, mat) -> list:
    out = []
    for sx in (-1.0, 1.0):
        p0 = Vector((sx * w_bot, y_bot, z_bot))
        p1 = Vector((sx * w_top, y_top, z_top))
        mid = (p0 + p1) * 0.5
        vec = p1 - p0
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        quat = Vector((0, 0, 1)).rotation_difference(vec.normalized())
        m = Matrix.Translation(mid) @ quat.to_matrix().to_4x4() @ Matrix.Diagonal((0.055, thick, vec.length + 0.04, 1.0))
        bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        mesh = bpy.data.meshes.new(f"{name}_{'r' if sx > 0 else 'l'}")
        bm.to_mesh(mesh)
        bm.free()
        mesh.materials.append(mat)
        obj = bpy.data.objects.new(mesh.name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        out.append(obj)
    return out


def _car_common(spec: dict, mats: dict) -> list:
    objs = []
    paint_name = spec["paint"]
    paint = mats[paint_name]
    glass = mats["window_dark"]
    trim = mats["car_trim"]

    half_l = spec["length"] * 0.5
    half_w = spec["width"] * 0.5
    wr = spec["wheel_r"]
    ww = spec["wheel_w"]
    wb = spec["wheelbase"] * 0.5

    # 1. Smooth sculpted monolithic body (lower + hood + cabin + roof in one continuous curve!)
    objs.append(_sculpted_loft("body_shell", spec["shell"], paint, smooth=True, subsurf=1))

    # 2. Properly sloped flush front windshield, rear window & side windows
    ws = spec["windshield"]
    objs.append(_quad_glass("windshield", ws[0], ws[1], ws[2], ws[3], glass))
    if spec.get("rear_glass"):
        rg = spec["rear_glass"]
        objs.append(_quad_glass("rear_glass", rg[0], rg[1], rg[2], rg[3], glass))
    sw = spec["side_glass"]
    objs.append(_side_window("side_glass", sw[0], sw[1], sw[2], sw[3], sw[4], sw[5], sw[6], sw[7], glass))

    # Crisp dark B-pillar & body-colored A/C pillars flush over glass
    for pname, yb, yt, wb_p, zb, wt_p, zt, thick, use_trim in spec["pillars"]:
        objs.extend(_pillar(pname, yb, yt, wb_p, zb, wt_p, zt, thick, trim if use_trim else paint))

    # 3. Front & rear lower bumper valances + dark side skirts
    z_skirt = spec["z_skirt"]
    objs.append(mk.box("bumper_f", (0.0, -half_l + 0.14, z_skirt + 0.10), (half_w * 1.88, 0.24, 0.20), mats, "car_trim", bevel_w=0.04))
    objs.append(mk.box("bumper_r", (0.0, half_l - 0.14, z_skirt + 0.11), (half_w * 1.88, 0.24, 0.22), mats, "car_trim", bevel_w=0.04))
    for sx in (-1.0, 1.0):
        objs.append(mk.box(f"skirt_{sx}", (sx * (half_w - 0.05), 0.0, z_skirt + 0.06), (0.07, wb * 1.62, 0.11), mats, "car_trim"))

    # 4. Recessed grille, sleek headlights, wrap-around taillights, mirrors, handles, EU plates
    z_lamp = spec["z_lamp"]
    objs.append(mk.box("grille", (0.0, -half_l + 0.02, z_lamp - 0.03), (half_w * 0.90, 0.08, 0.15), mats, "car_trim", bevel_w=0.02))
    for sx in (-1.0, 1.0):
        objs.append(mk.box(f"head_{sx}", (sx * (half_w - 0.28), -half_l + 0.06, z_lamp), (0.34, 0.12, 0.12), mats, "car_headlight", bevel_w=0.025))
        objs.append(mk.box(f"tail_{sx}", (sx * (half_w - 0.28), half_l - 0.06, z_lamp + 0.05), (0.38, 0.12, 0.13), mats, "car_taillight", bevel_w=0.025))
        objs.append(mk.box(
            f"mirror_{sx}", (sx * (half_w + 0.05), spec["y_mirror"], spec["z_belt"] + 0.05),
            (0.16, 0.11, 0.085), mats, paint_name, bevel_w=0.02,
        ))
        for hy in spec["handles"]:
            objs.append(mk.box(f"hdl_{sx}_{hy}", (sx * (half_w - 0.01), hy, spec["z_belt"] - 0.09), (0.04, 0.14, 0.03), mats, "car_trim"))

    for tag, py, y_sign in (("f", -half_l - 0.01, -1.0), ("r", half_l + 0.01, 1.0)):
        zp = z_skirt + 0.16 if tag == "f" else z_lamp - 0.10
        objs.append(mk.box(f"plate_{tag}", (0.0, py, zp), (0.48, 0.02, 0.105), mats, "facade_white"))
        objs.append(mk.box(f"eu_{tag}", (y_sign * 0.21, py, zp), (0.055, 0.024, 0.105), mats, "sign_blue"))

    if spec.get("roof_rails"):
        y0, y1, zr, wr_x = spec["roof_rails"]
        for sx in (-1.0, 1.0):
            objs.append(mk.box(f"rail_{sx}", (sx * wr_x, (y0 + y1) * 0.5, zr), (0.038, y1 - y0, 0.038), mats, "car_alloy"))

    # 5. 4 detailed 5-spoke wheels + wheel arches
    wx = half_w - ww * 0.44
    for sx in (-1.0, 1.0):
        for sy, wy in (("f", -wb), ("r", wb)):
            objs.extend(_wheel(f"w_{sx}_{sy}", sx * wx, wy, wr, ww, mats))
            objs.append(mk.cylinder(
                f"arch_{sx}_{sy}", (sx * (half_w - 0.11), wy, wr + 0.02), wr * 1.12, 0.14,
                mats, "car_trim", axis="X", segments=14,
            ))
    return objs


def parked_sedan(_rng, mats: dict) -> list:
    return _car_common({
        "paint": "car_navy",
        "length": 4.46, "width": 1.82, "wheelbase": 2.66, "wheel_r": 0.33, "wheel_w": 0.22,
        "z_skirt": 0.20, "z_lamp": 0.63, "z_belt": 0.90, "y_mirror": -0.66,
        "handles": (-0.25, 0.68),
        "shell": [
            (-2.24, [(0.74, 0.26), (0.82, 0.58), (0.76, 0.68), (0.58, 0.72)]),
            (-1.90, [(0.84, 0.23), (0.90, 0.68), (0.84, 0.80), (0.64, 0.84)]),
            (-1.02, [(0.88, 0.22), (0.91, 0.84), (0.85, 0.92), (0.66, 0.94)]),
            (-0.32, [(0.88, 0.22), (0.91, 0.86), (0.72, 1.34), (0.56, 1.43)]),
            (0.78,  [(0.88, 0.22), (0.91, 0.88), (0.72, 1.34), (0.56, 1.43)]),
            (1.48,  [(0.87, 0.23), (0.90, 0.90), (0.83, 0.96), (0.64, 0.98)]),
            (2.06,  [(0.83, 0.25), (0.88, 0.84), (0.80, 0.92), (0.62, 0.94)]),
            (2.24,  [(0.74, 0.28), (0.82, 0.72), (0.74, 0.84), (0.58, 0.86)]),
        ],
        "windshield": ((-0.98, 0.92), (-0.34, 1.38), 0.74, 0.61),
        "rear_glass": ((0.80, 1.38), (1.44, 0.95), 0.61, 0.73),
        "side_glass": (-0.86, -0.32, 0.76, 1.34, 0.88, 0.91, 0.70, 1.36),
        "pillars": [
            ("pb", 0.16, 0.18, 0.88, 0.90, 0.71, 1.37, 0.09, True),
        ],
    }, mats)


def parked_hatchback(_rng, mats: dict) -> list:
    return _car_common({
        "paint": "car_silver",
        "length": 4.06, "width": 1.78, "wheelbase": 2.52, "wheel_r": 0.32, "wheel_w": 0.21,
        "z_skirt": 0.20, "z_lamp": 0.63, "z_belt": 0.91, "y_mirror": -0.58,
        "handles": (-0.22, 0.62),
        "shell": [
            (-2.04, [(0.72, 0.26), (0.80, 0.58), (0.74, 0.70), (0.56, 0.74)]),
            (-1.68, [(0.82, 0.23), (0.88, 0.72), (0.82, 0.84), (0.62, 0.88)]),
            (-0.90, [(0.86, 0.22), (0.89, 0.86), (0.83, 0.94), (0.65, 0.96)]),
            (-0.24, [(0.86, 0.22), (0.89, 0.88), (0.70, 1.38), (0.55, 1.47)]),
            (1.26,  [(0.86, 0.22), (0.89, 0.90), (0.70, 1.38), (0.55, 1.46)]),
            (1.88,  [(0.82, 0.25), (0.87, 0.86), (0.78, 0.96), (0.62, 0.98)]),
            (2.04,  [(0.74, 0.28), (0.80, 0.72), (0.74, 0.86), (0.58, 0.88)]),
        ],
        "windshield": ((-0.86, 0.94), (-0.26, 1.42), 0.72, 0.60),
        "rear_glass": ((1.28, 1.41), (1.84, 0.96), 0.59, 0.70),
        "side_glass": (-0.74, -0.24, 1.22, 1.66, 0.86, 0.92, 0.68, 1.40),
        "pillars": [
            ("pb", 0.24, 0.26, 0.86, 0.91, 0.69, 1.41, 0.09, True),
        ],
    }, mats)


def parked_estate(_rng, mats: dict) -> list:
    return _car_common({
        "paint": "car_green",
        "length": 4.56, "width": 1.82, "wheelbase": 2.72, "wheel_r": 0.33, "wheel_w": 0.22,
        "z_skirt": 0.20, "z_lamp": 0.64, "z_belt": 0.91, "y_mirror": -0.66,
        "handles": (-0.26, 0.68),
        "roof_rails": (-0.22, 1.60, 1.48, 0.54),
        "shell": [
            (-2.28, [(0.74, 0.26), (0.82, 0.58), (0.76, 0.70), (0.58, 0.74)]),
            (-1.92, [(0.84, 0.23), (0.90, 0.70), (0.84, 0.82), (0.64, 0.86)]),
            (-1.00, [(0.88, 0.22), (0.91, 0.86), (0.85, 0.93), (0.66, 0.95)]),
            (-0.30, [(0.88, 0.22), (0.91, 0.88), (0.72, 1.38), (0.56, 1.47)]),
            (1.68,  [(0.88, 0.22), (0.91, 0.90), (0.72, 1.38), (0.56, 1.46)]),
            (2.14,  [(0.83, 0.25), (0.88, 0.86), (0.80, 0.96), (0.62, 0.98)]),
            (2.28,  [(0.74, 0.28), (0.82, 0.72), (0.74, 0.86), (0.58, 0.88)]),
        ],
        "windshield": ((-0.96, 0.93), (-0.32, 1.42), 0.74, 0.61),
        "rear_glass": ((1.70, 1.41), (2.12, 0.96), 0.60, 0.72),
        "side_glass": (-0.84, -0.30, 1.64, 1.98, 0.88, 0.92, 0.70, 1.40),
        "pillars": [
            ("pb", 0.18, 0.20, 0.88, 0.91, 0.71, 1.41, 0.09, True),
            ("pc", 1.12, 1.08, 0.88, 0.92, 0.71, 1.41, 0.09, True),
        ],
    }, mats)


def parked_van(_rng, mats: dict) -> list:
    return _car_common({
        "paint": "car_white",
        "length": 4.84, "width": 1.94, "wheelbase": 2.96, "wheel_r": 0.36, "wheel_w": 0.24,
        "z_skirt": 0.24, "z_lamp": 0.72, "z_belt": 1.06, "y_mirror": -1.16,
        "handles": (-0.65, 0.45),
        "shell": [
            (-2.42, [(0.82, 0.30), (0.90, 0.72), (0.86, 0.92), (0.68, 0.98)]),
            (-1.98, [(0.92, 0.26), (0.96, 0.94), (0.91, 1.08), (0.74, 1.12)]),
            (-1.16, [(0.94, 0.25), (0.97, 1.06), (0.88, 1.86), (0.72, 1.96)]),
            (2.20,  [(0.94, 0.25), (0.97, 1.08), (0.88, 1.86), (0.72, 1.96)]),
            (2.42,  [(0.86, 0.28), (0.92, 1.04), (0.84, 1.78), (0.68, 1.88)]),
        ],
        "windshield": ((-1.94, 1.10), (-1.18, 1.88), 0.82, 0.76),
        "rear_glass": None,
        "side_glass": (-1.78, -1.16, -0.42, -0.36, 0.94, 1.08, 0.87, 1.84),
        "pillars": [
            ("pb", -0.40, -0.40, 0.94, 1.08, 0.87, 1.86, 0.10, True),
        ],
    }, mats)
