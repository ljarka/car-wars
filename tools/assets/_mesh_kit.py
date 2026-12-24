"""Modern-remake mesh kit for the Blender generators (ADR 0016 item 6, look round 2).

Builds smooth-shaded, bevelled meshes with crisp feature lines instead of flat low-poly boxes:
lofted cross-sections, lathed profiles, bevelled boxes, PBR materials, sharp-by-angle normals.
Blender is Z-up, front of a vehicle is -Y, left is +X (Kenney convention, see cars/generate.py).
"""
import math

import bmesh
import bpy

# ---------------------------------------------------------------------------
# Materials
# ---------------------------------------------------------------------------

MATERIAL_SPECS = {
    # name: (base rgb, metallic, roughness, emission rgb or None, emission strength, coat)
    "paint": ((0.62, 0.13, 0.04), 0.35, 0.30, None, 0.0, 1.0),
    "chrome": ((0.92, 0.92, 0.94), 1.0, 0.10, None, 0.0, 0.0),
    "glass": ((0.03, 0.045, 0.06), 0.5, 0.04, None, 0.0, 0.0),
    "trim_black": ((0.025, 0.025, 0.028), 0.0, 0.55, None, 0.0, 0.0),
    "rubber": ((0.03, 0.03, 0.032), 0.0, 0.88, None, 0.0, 0.0),
    # T-043: car floor pan, frame and underbody parts (road grime grey, not paint).
    "underbody": ((0.075, 0.072, 0.068), 0.35, 0.78, None, 0.0, 0.0),
    # Lugged tyre carcass with UVs (the game lays a tread normal map on it, `TyreTread`).
    "tyre_lug": ((0.035, 0.035, 0.037), 0.0, 0.85, None, 0.0, 0.0),
    "rim_dark": ((0.10, 0.10, 0.11), 0.85, 0.32, None, 0.0, 0.0),
    "steel": ((0.16, 0.16, 0.17), 0.75, 0.42, None, 0.0, 0.0),
    # Anti-slip steel decks (the game swaps in the Crusher arm's diamond-plate material).
    "tread_plate": ((0.42, 0.42, 0.43), 0.75, 0.45, None, 0.0, 0.0),
    "rust": ((0.30, 0.12, 0.05), 0.2, 0.8, None, 0.0, 0.0),
    "headlight": ((1.0, 0.95, 0.82), 0.0, 0.1, (1.0, 0.93, 0.75), 2.5, 0.0),
    "taillight": ((0.55, 0.02, 0.02), 0.0, 0.2, (1.0, 0.06, 0.03), 0.4, 0.0),
    "amber": ((0.9, 0.45, 0.02), 0.0, 0.2, (1.0, 0.5, 0.05), 0.3, 0.0),
    "stripe": ((0.92, 0.90, 0.84), 0.2, 0.35, None, 0.0, 1.0),
    # Arena kit (weathered 1970s desert Americana).
    "rock": ((0.7, 0.42, 0.26), 0.0, 0.9, None, 0.0, 0.0),
    "wood": ((0.36, 0.24, 0.15), 0.0, 0.85, None, 0.0, 0.0),
    "wood_grey": ((0.50, 0.45, 0.38), 0.0, 0.9, None, 0.0, 0.0),
    "galv": ((0.58, 0.59, 0.58), 0.75, 0.48, None, 0.0, 0.0),
    "paint_teal": ((0.08, 0.40, 0.40), 0.1, 0.6, None, 0.0, 0.0),
    "paint_cream": ((0.86, 0.80, 0.66), 0.0, 0.7, None, 0.0, 0.0),
    "paint_red": ((0.62, 0.09, 0.05), 0.1, 0.55, None, 0.0, 0.0),
    "paint_yellow": ((0.95, 0.66, 0.08), 0.0, 0.55, None, 0.0, 0.0),
    "paint_orange": ((0.92, 0.36, 0.06), 0.0, 0.55, None, 0.0, 0.0),
    "concrete": ((0.62, 0.58, 0.52), 0.0, 0.92, None, 0.0, 0.0),
    "cactus": ((0.20, 0.34, 0.15), 0.0, 0.8, None, 0.0, 0.0),
    "neon": ((1.0, 0.4, 0.2), 0.0, 0.3, (1.0, 0.35, 0.15), 3.0, 0.0),
    "lamp": ((1.0, 0.9, 0.7), 0.0, 0.3, (1.0, 0.85, 0.6), 2.0, 0.0),
    "rope": ((0.55, 0.45, 0.30), 0.0, 0.95, None, 0.0, 0.0),
    # Farm kit.
    "water": ((0.10, 0.22, 0.20), 0.0, 0.05, None, 0.0, 0.0),
    "mud": ((0.16, 0.13, 0.08), 0.0, 0.4, None, 0.0, 0.0),
    "reed": ((0.40, 0.46, 0.18), 0.0, 0.8, None, 0.0, 0.0),
    "cattail": ((0.30, 0.17, 0.08), 0.0, 0.9, None, 0.0, 0.0),
    "hay": ((0.84, 0.66, 0.30), 0.0, 0.95, None, 0.0, 0.0),
    "barn_red": ((0.48, 0.07, 0.04), 0.0, 0.75, None, 0.0, 0.0),
    "trim_white": ((0.90, 0.88, 0.82), 0.0, 0.7, None, 0.0, 0.0),
    "roof_tin": ((0.40, 0.39, 0.37), 0.6, 0.55, None, 0.0, 0.0),
    "rock_grey": ((0.45, 0.43, 0.40), 0.0, 0.9, None, 0.0, 0.0),
    # Alpine kit (T-057).
    "snow": ((0.80, 0.86, 0.94), 0.0, 0.8, None, 0.0, 0.0),
    "boulder": ((0.17, 0.17, 0.19), 0.0, 0.9, None, 0.0, 0.0),
    "timber": ((0.27, 0.145, 0.07), 0.0, 0.8, None, 0.0, 0.0),
    "ballast": ((0.30, 0.31, 0.33), 0.0, 0.95, None, 0.0, 0.0),
    # Frost Pass train (T-058).
    "loco_green": ((0.035, 0.155, 0.085), 0.0, 0.38, None, 0.0, 0.0),
    "brass_paint": ((0.74, 0.47, 0.13), 0.0, 0.35, None, 0.0, 0.0),
    "bark": ((0.17, 0.105, 0.065), 0.0, 0.95, None, 0.0, 0.0),
    "log_cut": ((0.62, 0.42, 0.22), 0.0, 0.85, None, 0.0, 0.0),
    "icicle": ((0.62, 0.80, 0.90), 0.0, 0.15, None, 0.0, 0.0),
    "window_warm": ((1.0, 0.68, 0.30), 0.0, 0.3, (1.0, 0.60, 0.22), 1.2, 0.0),
    # Weapon kit (tools/assets/weapons).
    "gunmetal": ((0.10, 0.105, 0.115), 0.85, 0.32, None, 0.0, 0.0),
    "olive": ((0.22, 0.25, 0.13), 0.15, 0.55, None, 0.0, 0.4),
    "brass": ((0.80, 0.58, 0.22), 1.0, 0.28, None, 0.0, 0.0),
    "warhead": ((0.78, 0.07, 0.04), 0.1, 0.35, None, 0.0, 0.8),
    "missile_white": ((0.86, 0.86, 0.82), 0.05, 0.4, None, 0.0, 0.6),
    "mine_green": ((0.17, 0.22, 0.11), 0.2, 0.62, None, 0.0, 0.0),
    "mine_red": ((0.75, 0.03, 0.02), 0.0, 0.3, (1.0, 0.05, 0.03), 1.2, 0.0),
}


def make_materials(overrides=None):
    """Creates every material once; `overrides` maps name -> base rgb (e.g. a per-car paint)."""
    overrides = overrides or {}
    mats = {}
    for name, (rgb, metal, rough, emit, strength, coat) in MATERIAL_SPECS.items():
        rgb = overrides.get(name, rgb)
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes["Principled BSDF"]
        bsdf.inputs["Base Color"].default_value = (*rgb, 1.0)
        bsdf.inputs["Metallic"].default_value = metal
        bsdf.inputs["Roughness"].default_value = rough
        if coat > 0.0:
            bsdf.inputs["Coat Weight"].default_value = coat
            bsdf.inputs["Coat Roughness"].default_value = 0.06
        if emit is not None:
            bsdf.inputs["Emission Color"].default_value = (*emit, 1.0)
            bsdf.inputs["Emission Strength"].default_value = strength
        mats[name] = mat
    return mats


# ---------------------------------------------------------------------------
# Object helpers
# ---------------------------------------------------------------------------

def new_object(name, bm, mat_names, mats):
    """Turns a bmesh into a linked object; face material_index refers to `mat_names`."""
    mesh = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    for mname in mat_names:
        mesh.materials.append(mats[mname])
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def apply_modifiers(obj):
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    for mod in list(obj.modifiers):
        bpy.ops.object.modifier_apply(modifier=mod.name)


def subdivide(obj, levels=1):
    mod = obj.modifiers.new("subd", "SUBSURF")
    mod.levels = levels
    mod.render_levels = levels
    apply_modifiers(obj)


def bevel(obj, width, segments=2, angle_deg=30.0):
    mod = obj.modifiers.new("bevel", "BEVEL")
    mod.width = width
    mod.segments = segments
    mod.limit_method = "ANGLE"
    mod.angle_limit = math.radians(angle_deg)
    mod.harden_normals = False
    apply_modifiers(obj)


def boolean_cut(obj, cutter, mat_name, mats):
    """Exact difference; the cut surface takes `mat_name` (e.g. dark wheel wells)."""
    cutter.data.materials.clear()
    cutter.data.materials.append(mats[mat_name])
    mod = obj.modifiers.new("cut", "BOOLEAN")
    mod.operation = "DIFFERENCE"
    mod.solver = "EXACT"
    mod.material_mode = "TRANSFER"
    mod.object = cutter
    apply_modifiers(obj)
    bpy.data.objects.remove(cutter, do_unlink=True)


def shade_sharp(obj, angle_deg=35.0):
    """Smooth shading with hard edges above `angle_deg` (exported as split normals)."""
    mesh = obj.data
    bm = bmesh.new()
    bm.from_mesh(mesh)
    limit = math.radians(angle_deg)
    for edge in bm.edges:
        sharp = (not edge.is_manifold) or (len(edge.link_faces) == 2 and
                                           edge.calc_face_angle(0.0) > limit)
        edge.smooth = not sharp
    for face in bm.faces:
        face.smooth = True
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()


def join(objects, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()
    out = bpy.context.view_layer.objects.active
    out.name = name
    out.data.name = name
    return out


def triangle_count(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


# ---------------------------------------------------------------------------
# Primitive builders (all return objects)
# ---------------------------------------------------------------------------

def loft(name, rings, mats, mat_name, closed_ring=True, cap=True, crease_cols=()):
    """Skins a list of vertex rings (each a list of (x, y, z)) into quads; caps both ends.
    `crease_cols` are ring indices whose longitudinal edges get a full subdivision crease."""
    bm = bmesh.new()
    layer = bm.edges.layers.float.get("crease_edge") or bm.edges.layers.float.new("crease_edge")
    vrings = [[bm.verts.new(p) for p in ring] for ring in rings]
    n = len(rings[0])
    span = n if closed_ring else n - 1
    for a, b in zip(vrings, vrings[1:]):
        for i in range(span):
            j = (i + 1) % n
            bm.faces.new((a[i], a[j], b[j], b[i]))
        for c in crease_cols:
            e = bm.edges.get((a[c], b[c]))
            if e is not None:
                e[layer] = 1.0
    if cap:
        bm.faces.new(list(reversed(vrings[0])))
        bm.faces.new(vrings[-1])
        for ring in (vrings[0], vrings[-1]):  # keep end caps flat through subdivision
            for i in range(span):
                e = bm.edges.get((ring[i], ring[(i + 1) % n]))
                if e is not None:
                    e[layer] = 1.0
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return new_object(name, bm, [mat_name], mats)


def lathe(name, profile, segments, mats, mat_name, axis="X", center=(0, 0, 0), bumps=None,
          uv=False):
    """Revolves a (radius, offset-along-axis) profile; `bumps(i_seg, i_prof) -> radius add`.
    `uv`: U = 0..1 around the axis, V = 0..1 along the profile (e.g. tyre tread textures)."""
    bm = bmesh.new()
    rings = []
    for s in range(segments):
        ang = 2.0 * math.pi * s / segments
        ring = []
        for k, (r, off) in enumerate(profile):
            rr = r + (bumps(s, k) if bumps else 0.0)
            c, d = rr * math.cos(ang), rr * math.sin(ang)
            if axis == "X":
                p = (center[0] + off, center[1] + c, center[2] + d)
            elif axis == "Y":
                p = (center[0] + c, center[1] + off, center[2] + d)
            else:
                p = (center[0] + c, center[1] + d, center[2] + off)
            ring.append(bm.verts.new(p))
        rings.append(ring)
    uv_layer = bm.loops.layers.uv.new("UVMap") if uv else None
    last = max(len(profile) - 1, 1)
    for s in range(segments):
        a, b = rings[s], rings[(s + 1) % segments]
        for k in range(len(profile) - 1):
            face = bm.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
            if uv_layer is not None:
                corners = ((s, k), (s, k + 1), (s + 1, k + 1), (s + 1, k))
                for loop, (cs, ck) in zip(face.loops, corners):
                    loop[uv_layer].uv = (cs / segments, ck / last)
    if not uv:
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return new_object(name, bm, [mat_name], mats)


def box(name, center, size, mats, mat_name, bevel_w=0.0, rot=(0.0, 0.0, 0.0), segments=2):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    obj = new_object(name, bm, [mat_name], mats)
    if bevel_w > 0.0:
        mod = obj.modifiers.new("bevel", "BEVEL")
        mod.width = bevel_w
        mod.segments = segments
        apply_modifiers(obj)
    obj.rotation_euler = rot
    obj.location = center
    return obj


def cylinder(name, center, radius, depth, mats, mat_name, axis="Y", segments=16, bevel_w=0.0):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=segments, radius1=radius, radius2=radius,
                          depth=depth)
    obj = new_object(name, bm, [mat_name], mats)
    if bevel_w > 0.0:
        mod = obj.modifiers.new("bevel", "BEVEL")
        mod.width = bevel_w
        mod.segments = 2
        mod.limit_method = "ANGLE"
        apply_modifiers(obj)
    if axis == "X":
        obj.rotation_euler = (0.0, math.pi / 2, 0.0)
    elif axis == "Y":
        obj.rotation_euler = (math.pi / 2, 0.0, 0.0)
    obj.location = center
    return obj


def tube(name, a, b, radius, mats, mat_name, segments=10):
    """Cylinder between points a and b."""
    ax, ay, az = a
    bx, by, bz = b
    dx, dy, dz = bx - ax, by - ay, bz - az
    length = math.sqrt(dx * dx + dy * dy + dz * dz)
    obj = cylinder(name, ((ax + bx) / 2, (ay + by) / 2, (az + bz) / 2), radius, length, mats,
                   mat_name, axis="Z", segments=segments)
    obj.rotation_mode = "QUATERNION"
    from mathutils import Vector
    obj.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(Vector((dx, dy, dz)))
    return obj


def mirror_x(obj):
    """Duplicates `obj` mirrored across X = 0 and returns the copy."""
    copy = obj.copy()
    copy.data = obj.data.copy()
    bpy.context.scene.collection.objects.link(copy)
    copy.location.x = -obj.location.x
    copy.scale.x = -obj.scale.x
    return copy


def bake_transforms(objects):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for o in objects:  # negative scale flips winding; fix normals
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(o.data)
        bm.free()
