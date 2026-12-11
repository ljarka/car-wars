"""Lofted 1970s car bodies (look round 2). A body is described by a `BodySpec`: longitudinal
stations for the lower tub and a greenhouse outline; `build_body` returns the joined, smoothed
`body` object with paint, glass, dark wheel wells and a crisp beltline crease.
"""
import bmesh
import bpy

import _mesh_kit as mk

# Ring layout (one side, from bottom centre to top centre), mirrored for the other side.
# Station = (y, half_width, z_bottom, z_belt, z_top_centre)


def _ring(st, tuck, crown):
    y, hw, zb, belt, zt = st
    mid = zb + (belt - zb) * 0.42
    right = [
        (hw - tuck - 0.06, y, zb),          # bottom flat edge
        (hw - tuck, y, zb + 0.06),          # rocker tuck-under
        (hw, y, mid),                       # lower body swell (widest)
        (hw - 0.005, y, belt),              # beltline crease
        (hw - 0.05, y, belt + 0.025),       # fender shoulder
        (hw * 0.62, y, zt),                 # hood / deck edge
    ]
    left = [(-x, yy, z) for (x, yy, z) in reversed(right)]
    return [(0.0, y, zb)] + right + [(0.0, y, zt + crown)] + left


def build_tub(spec, mats):
    rings = [_ring(st, spec["tuck"], spec["crown"]) for st in spec["stations"]]
    # Crease the beltline (index 4 right, 10 left) so the subdivided body keeps a sharp line.
    tub = mk.loft("tub", rings, mats, "paint", crease_cols=(4, 5, 9, 10))
    mk.subdivide(tub, 2)  # T-043: two levels, rounder panels and smoother highlights
    _underbody_floor(tub, mats)
    return tub


def _underbody_floor(tub, mats):
    """T-043: the downward-facing floor of the tub is underbody grey, not paint."""
    tub.data.materials.append(mats["underbody"])
    idx = len(tub.data.materials) - 1
    for poly in tub.data.polygons:
        if poly.normal.z < -0.55:
            poly.material_index = idx


def build_greenhouse(spec, mats):
    """Fastback / notchback cabin: side windows, windshield and back light are inset glass."""
    g = spec["greenhouse"]
    zb, zr = g["z_base"], g["z_roof"]
    wb, wr = g["w_base"], g["w_roof"]
    b0, b1, b2 = g["y_base"]          # windshield foot, window rear foot, deck foot
    r0, r1 = g["y_roof"]              # roof front, roof rear
    bm = bmesh.new()
    v = {}
    for side, sx in (("L", 1.0), ("R", -1.0)):
        v["B0" + side] = bm.verts.new((sx * wb, b0, zb))
        v["B1" + side] = bm.verts.new((sx * wb * 0.99, b1, zb))
        v["B2" + side] = bm.verts.new((sx * wb * 0.94, b2, zb - g["deck_drop"]))
        v["R0" + side] = bm.verts.new((sx * wr, r0, zr))
        v["R1" + side] = bm.verts.new((sx * wr * 0.98, r1, zr - 0.01))
    f = bm.faces.new
    glass_faces = []
    glass_faces.append(f((v["B0L"], v["B1L"], v["R1L"], v["R0L"])))       # left window
    glass_faces.append(f((v["B0R"], v["R0R"], v["R1R"], v["B1R"])))       # right window
    f((v["B1L"], v["B2L"], v["R1L"]))                                      # left sail panel
    f((v["B1R"], v["R1R"], v["B2R"]))                                      # right sail panel
    glass_faces.append(f((v["B0R"], v["B0L"], v["R0L"], v["R0R"])))       # windshield
    f((v["R0L"], v["R1L"], v["R1R"], v["R0R"]))                            # roof
    glass_faces.append(f((v["R1L"], v["B2L"], v["B2R"], v["R1R"])))       # back light
    f((v["B0L"], v["B0R"], v["B1R"], v["B2R"], v["B2L"], v["B1L"]))        # floor
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    res = bmesh.ops.inset_individual(bm, faces=glass_faces, thickness=g["frame"], depth=-0.012)
    for face in glass_faces:
        face.material_index = 1
    frame_mat = 4 if g.get("chrome_trim") else 0  # T-043: 70s chrome window surrounds
    for face in res["faces"]:
        face.material_index = frame_mat
    # Slots 2-3 and 5-6 are what the solidify shell below maps 0-1 and 3-4 to (offset 2).
    gh = mk.new_object("greenhouse", bm, ["paint", "glass", "trim_black", "trim_black", "chrome",
                                          "trim_black", "trim_black"], mats)
    mk.bevel(gh, 0.04, 3, 25.0)
    # T-043: a dark inner shell (headliner, pillars) seen through the tinted glass.
    shell = gh.modifiers.new("interior", "SOLIDIFY")
    shell.thickness = 0.02
    shell.offset = -1.0  # behind the faces: inward (normals point out)
    shell.use_flip_normals = False
    shell.material_offset = 2
    shell.material_offset_rim = 2
    mk.apply_modifiers(gh)
    return gh


def cut_wheel_wells(body, spec, mats):
    r, depth = spec["arch_radius"], 0.5
    for y in (spec["front_axle_y"], spec["rear_axle_y"]):
        for sx in (1.0, -1.0):
            cutter = mk.cylinder("arch", (sx * (spec["arch_inner_x"] + depth / 2), y,
                                          spec["wheel_z"]), r, depth, mats, "trim_black",
                                 axis="X", segments=28)
            mk.boolean_cut(body, cutter, "trim_black", mats)


def build_body(spec, mats):
    """Tub + optional greenhouse; wheel wells are cut only when `arch_radius` > 0."""
    tub = build_tub(spec, mats)
    if spec.get("arch_radius", 0.0) > 0.0:
        cut_wheel_wells(tub, spec, mats)
    if spec.get("greenhouse"):
        return [tub, build_greenhouse(spec, mats)]
    return [tub]


def chrome_bumper(name, y, z, half_w, mats, depth=0.10, height=0.11, wrap=0.12, front=True):
    """Bar with wrapped ends (classic 70s chrome blade)."""
    sy = -1.0 if front else 1.0
    parts = [mk.box(name, (0.0, y, z), (2 * half_w, depth, height), mats, "chrome", 0.035)]
    for sx in (1.0, -1.0):
        end = mk.box(name + "_end", (sx * (half_w + wrap * 0.35), y - sy * wrap * 0.45, z),
                     (wrap, depth, height), mats, "chrome", 0.035, rot=(0, 0, sx * sy * 0.6))
        parts.append(end)
    return parts


def round_light(name, x, y, z, radius, mats, lens="headlight", front=True):
    sy = -1.0 if front else 1.0
    bezel = mk.cylinder(name + "_bezel", (x, y, z), radius * 1.25, 0.05, mats, "chrome",
                        axis="Y", segments=18, bevel_w=0.008)
    glass = mk.cylinder(name, (x, y + sy * 0.022, z), radius, 0.02, mats, lens, axis="Y",
                        segments=18)
    return [bezel, glass]


def keep_materials_used(obj):
    """Drops material slots no face uses (keeps the GLB surface list short for draw calls)."""
    used = {p.material_index for p in obj.data.polygons}
    for idx in sorted(range(len(obj.data.materials)), reverse=True):
        if idx not in used:
            obj.active_material_index = idx
            bpy.context.view_layer.objects.active = obj
            bpy.ops.object.material_slot_remove()
