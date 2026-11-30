"""Reusable Blender bmesh builders, PBR materials, and combat wheel generator for Car Wars cars.

Coordinate convention (matches imported Kenney Car Kit GLBs in Blender Z-up):
  X: left (+X) / right (-X), symmetric around 0
  Y: front (-Y) / back (+Y)  (export_yup=True maps Blender -Y -> Godot +Z)
  Z: up (+Z), ground plane at Z = 0.0
"""
import math

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector


# Material palette shared across all combat cars (low-poly stylized PBR).
MATERIAL_SPECS = {
    "gunmetal": ((0.11, 0.125, 0.15, 1.0), 0.78, 0.38, None, 0.0),
    "armor_plate": ((0.19, 0.21, 0.25, 1.0), 0.62, 0.46, None, 0.0),
    "dark_trim": ((0.06, 0.065, 0.075, 1.0), 0.25, 0.65, None, 0.0),
    "chrome": ((0.76, 0.80, 0.85, 1.0), 0.92, 0.20, None, 0.0),
    "hazard_amber": ((0.92, 0.54, 0.06, 1.0), 0.15, 0.42, None, 0.0),
    "headlight": ((1.0, 0.94, 0.76, 1.0), 0.0, 0.15, (1.0, 0.93, 0.70, 1.0), 3.0),
    "taillight": ((0.35, 0.03, 0.03, 1.0), 0.1, 0.22, (0.75, 0.05, 0.03, 1.0), 0.5),
    "plasma_cyan": ((0.18, 0.82, 1.0, 1.0), 0.1, 0.18, (0.15, 0.78, 1.0, 1.0), 2.8),
    "missile_red": ((0.78, 0.12, 0.08, 1.0), 0.25, 0.40, None, 0.0),
    "rubber": ((0.075, 0.08, 0.09, 1.0), 0.0, 0.88, None, 0.0),
    "rim_alloy": ((0.44, 0.47, 0.52, 1.0), 0.84, 0.28, None, 0.0),
}


def make_materials():
    """Create and return dict[name -> bpy.types.Material]."""
    mats = {}
    for name, (base, metal, rough, emis, emis_str) in MATERIAL_SPECS.items():
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        bsdf.inputs["Base Color"].default_value = base
        bsdf.inputs["Metallic"].default_value = metal
        bsdf.inputs["Roughness"].default_value = rough
        if emis is not None and emis_str > 0.0:
            bsdf.inputs["Emission Color"].default_value = emis
            bsdf.inputs["Emission Strength"].default_value = emis_str
        mats[name] = mat
    return mats


class KitBuilder:
    """Accumulates multi-material low-poly combat parts into a single flat-shaded mesh."""

    def __init__(self, name, mats):
        self.name = name
        self.mats = mats
        self.mat_order = []
        self.mat_index = {}
        self.bm = bmesh.new()

    def _slot(self, mat_name):
        if mat_name not in self.mat_index:
            self.mat_index[mat_name] = len(self.mat_order)
            self.mat_order.append(self.mats[mat_name])
        return self.mat_index[mat_name]

    def _stamp(self, geom_verts, mat_name):
        idx = self._slot(mat_name)
        vset = set(geom_verts)
        for f in self.bm.faces:
            if all(v in vset for v in f.verts):
                f.material_index = idx

    def box(self, center, size, mat="gunmetal", rot_deg=(0.0, 0.0, 0.0), mirror_x=False):
        sides = (-1.0, 1.0) if mirror_x else (1.0,)
        for s in sides:
            cx = center[0] * s
            rx, ry, rz = (math.radians(a) for a in rot_deg)
            if mirror_x and s < 0:
                ry = -ry
                rz = -rz
            xform = (
                Matrix.Translation((cx, center[1], center[2]))
                @ Euler((rx, ry, rz), "XYZ").to_matrix().to_4x4()
                @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
            )
            res = bmesh.ops.create_cube(self.bm, size=1.0, matrix=xform)
            self._stamp(res["verts"], mat)

    def wedge(self, center, size, mat="armor_plate", slope_axis="y", rot_deg=(0.0, 0.0, 0.0),
              mirror_x=False):
        """Beveled/sloped armor block: tapers top edge along -Y (front) or +Y (back)."""
        sides = (-1.0, 1.0) if mirror_x else (1.0,)
        for s in sides:
            cx = center[0] * s
            rx, ry, rz = (math.radians(a) for a in rot_deg)
            if mirror_x and s < 0:
                ry = -ry
                rz = -rz
            xform = (
                Matrix.Translation((cx, center[1], center[2]))
                @ Euler((rx, ry, rz), "XYZ").to_matrix().to_4x4()
            )
            hx, hy, hz = size[0] * 0.5, size[1] * 0.5, size[2] * 0.5
            taper_front = 0.55 if slope_axis == "y" else 1.0
            taper_back = 0.55 if slope_axis == "-y" else 1.0
            coords = [
                (-hx, -hy, -hz), (hx, -hy, -hz), (hx, hy, -hz), (-hx, hy, -hz),
                (-hx * 0.92, -hy * taper_front, hz), (hx * 0.92, -hy * taper_front, hz),
                (hx * 0.92, hy * taper_back, hz), (-hx * 0.92, hy * taper_back, hz),
            ]
            verts = [self.bm.verts.new(xform @ Vector(c)) for c in coords]
            faces = [
                (0, 3, 2, 1), (4, 5, 6, 7),
                (0, 1, 5, 4), (2, 3, 7, 6),
                (1, 2, 6, 5), (3, 0, 4, 7),
            ]
            idx = self._slot(mat)
            for f_idx in faces:
                face = self.bm.faces.new([verts[i] for i in f_idx])
                face.material_index = idx

    def cyl(self, center, radius, depth, mat="gunmetal", segments=8, rot_deg=(0.0, 0.0, 0.0),
            radius2=None, mirror_x=False):
        r2 = radius if radius2 is None else radius2
        sides = (-1.0, 1.0) if mirror_x else (1.0,)
        for s in sides:
            cx = center[0] * s
            rx, ry, rz = (math.radians(a) for a in rot_deg)
            if mirror_x and s < 0:
                ry = -ry
                rz = -rz
            xform = (
                Matrix.Translation((cx, center[1], center[2]))
                @ Euler((rx, ry, rz), "XYZ").to_matrix().to_4x4()
            )
            res = bmesh.ops.create_cone(
                self.bm, cap_ends=True, cap_tris=False, segments=segments,
                radius1=radius, radius2=r2, depth=depth, matrix=xform,
            )
            self._stamp(res["verts"], mat)

    def tube(self, p0, p1, radius, mat="gunmetal", segments=6, mirror_x=False):
        """Cylinder segment connecting 3D points p0 -> p1 (great for roll cages & bullbars)."""
        sides = (-1.0, 1.0) if mirror_x else (1.0,)
        for s in sides:
            v0 = Vector((p0[0] * s, p0[1], p0[2]))
            v1 = Vector((p1[0] * s, p1[1], p1[2]))
            vec = v1 - v0
            length = vec.length
            if length < 1e-5:
                continue
            mid = (v0 + v1) * 0.5
            quat = Vector((0.0, 0.0, 1.0)).rotation_difference(vec.normalized())
            xform = Matrix.Translation(mid) @ quat.to_matrix().to_4x4()
            res = bmesh.ops.create_cone(
                self.bm, cap_ends=True, cap_tris=False, segments=segments,
                radius1=radius, radius2=radius, depth=length, matrix=xform,
            )
            self._stamp(res["verts"], mat)

    def fender_arch(self, x_outer, y_wheel, z_wheel=0.30, radius=0.35, width=0.11,
                    mat="armor_plate"):
        """Angular 5-segment flared wheel arch hugging both left (+X) and right (-X) wheels."""
        angles = [math.radians(a) for a in (15, 52, 90, 128, 165)]
        pts = [(x_outer, y_wheel - math.cos(a) * radius, z_wheel + math.sin(a) * radius)
               for a in angles]
        for i in range(len(pts) - 1):
            p0, p1 = pts[i], pts[i + 1]
            mid = ((p0[0] + p1[0]) * 0.5, (p0[1] + p1[1]) * 0.5, (p0[2] + p1[2]) * 0.5)
            dy, dz = p1[1] - p0[1], p1[2] - p0[2]
            seg_len = math.hypot(dy, dz) + 0.025
            ang = math.degrees(math.atan2(dz, dy))
            self.box(mid, (width, seg_len, 0.055), mat=mat, rot_deg=(ang, 0.0, 0.0), mirror_x=True)

    def lightbar(self, y, z, half_w=0.34, count=4, mat_frame="gunmetal"):
        """Roof-mounted tactical off-road LED lightbar."""
        self.tube((-half_w, y, z), (half_w, y, z), 0.020, mat=mat_frame)
        self.tube((half_w, y, z), (half_w + 0.04, y, z - 0.07), 0.018, mat=mat_frame, mirror_x=True)
        for i in range(count):
            t = -1.0 + 2.0 * (i + 0.5) / count
            x = t * (half_w - 0.06)
            self.box((x, y, z + 0.03), (0.095, 0.075, 0.065), mat=mat_frame)
            self.box((x, y - 0.038, z + 0.03), (0.072, 0.018, 0.046), mat="headlight")

    def build_object(self):
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        mesh = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(mesh)
        self.bm.free()
        mesh.update()
        for poly in mesh.polygons:
            poly.use_smooth = False
        for m in self.mat_order:
            mesh.materials.append(m)
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        return obj


def build_combat_wheel_mesh(name, mats, radius=0.30, width=0.34, is_left=True,
                            hub_spike=False, tread_count=10):
    """Build a chunky low-poly combat wheel centered at origin, axis along X.

    Outer radius is exact `radius` (0.30) so wheel spin & chassis ride height stay identical.
    """
    bm = bmesh.new()
    mat_list = [mats["rubber"], mats["rim_alloy"], mats["gunmetal"], mats["chrome"]]
    # 0=rubber, 1=rim_alloy, 2=gunmetal, 3=chrome
    rot_x = Euler((0.0, math.radians(90.0), 0.0), "XYZ").to_matrix().to_4x4()
    sign = 1.0 if is_left else -1.0

    def stamp(verts, mat_i):
        vset = set(verts)
        for f in bm.faces:
            if all(v in vset for v in f.verts):
                f.material_index = mat_i

    # Main rubber tire barrel (slightly inset by 0.012 so tread lugs reach exact radius 0.30).
    tire_r = radius - 0.012
    segs = 14
    res = bmesh.ops.create_cone(
        bm, cap_ends=True, cap_tris=False, segments=segs,
        radius1=tire_r, radius2=tire_r, depth=width * 0.86, matrix=rot_x,
    )
    stamp(res["verts"], 0)

    # Beveled sidewall shoulders for a meatier tire silhouette.
    for s in (-1.0, 1.0):
        xform = Matrix.Translation((s * width * 0.45, 0.0, 0.0)) @ rot_x
        res = bmesh.ops.create_cone(
            bm, cap_ends=True, cap_tris=False, segments=segs,
            radius1=tire_r * (0.86 if s < 0 else 0.94),
            radius2=tire_r * (0.94 if s < 0 else 0.86),
            depth=width * 0.08, matrix=xform,
        )
        stamp(res["verts"], 0)

    # Chunky off-road tread lugs around circumference (reaches exact radius = 0.30).
    lug_h = 0.022
    lug_r = tire_r + lug_h * 0.5 - 0.002
    for i in range(tread_count):
        ang = 2.0 * math.pi * i / tread_count
        y = math.cos(ang) * lug_r
        z = math.sin(ang) * lug_r
        xform = (
            Matrix.Translation((0.0, y, z))
            @ Euler((ang, 0.0, 0.0), "XYZ").to_matrix().to_4x4()
            @ Matrix.Diagonal((width * 0.80, lug_h, 0.055, 1.0))
        )
        res = bmesh.ops.create_cube(bm, size=1.0, matrix=xform)
        stamp(res["verts"], 0)

    # Recessed metallic rim barrel on outer face.
    rim_r = radius * 0.60
    rim_x = sign * (width * 0.43)
    res = bmesh.ops.create_cone(
        bm, cap_ends=True, cap_tris=False, segments=10,
        radius1=rim_r, radius2=rim_r, depth=0.06,
        matrix=Matrix.Translation((rim_x, 0.0, 0.0)) @ rot_x,
    )
    stamp(res["verts"], 2)  # dark inner rim dish

    # Alloy outer rim lip ring (octagonal/10-sided) + 5 heavy spokes.
    for i in range(5):
        ang = 2.0 * math.pi * i / 5.0
        sy = math.cos(ang) * rim_r * 0.48
        sz = math.sin(ang) * rim_r * 0.48
        xform = (
            Matrix.Translation((sign * (width * 0.475), sy, sz))
            @ Euler((ang, 0.0, 0.0), "XYZ").to_matrix().to_4x4()
            @ Matrix.Diagonal((0.032, rim_r * 0.88, 0.048, 1.0))
        )
        res = bmesh.ops.create_cube(bm, size=1.0, matrix=xform)
        stamp(res["verts"], 1)

    # Center hub cap (+ optional short combat hub spike on heavy vehicles).
    hub_x = sign * (width * 0.50)
    if hub_spike:
        r1 = 0.065 if is_left else 0.014
        r2 = 0.014 if is_left else 0.065
        res = bmesh.ops.create_cone(
            bm, cap_ends=True, cap_tris=False, segments=6,
            radius1=r1, radius2=r2, depth=0.095,
            matrix=Matrix.Translation((hub_x + sign * 0.035, 0.0, 0.0)) @ rot_x,
        )
        stamp(res["verts"], 3)
    else:
        res = bmesh.ops.create_cone(
            bm, cap_ends=True, cap_tris=False, segments=6,
            radius1=0.065, radius2=0.065, depth=0.045,
            matrix=Matrix.Translation((hub_x, 0.0, 0.0)) @ rot_x,
        )
        stamp(res["verts"], 3)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    for poly in mesh.polygons:
        poly.use_smooth = False
    for m in mat_list:
        mesh.materials.append(m)
    return mesh
