"""Pickup crates (crate look pass): wooden / painted planked crates with stencilled markings
instead of glowing cubes (Vigilante-8-style). Output `<crate>.glb`, one `crate` mesh each,
centred on the origin (Blender Z-up), edge `SIZE` m.

- `weapon_crate`: bare wood, white `?` on every side + `WEAPONS` stencil (`?` Weapon Crate).
- `repair_crate`: olive army paint, white cross + `REPAIR` stencil (Repair Kit).
- `special_crate`: olive army paint, gold star + `SPECIAL` stencil, gold corner caps (Golden
  Special Crate, used from T-013).
- `drone_crate`: sky-blue paint, white quadcopter (top view: body, X arms, four rotor rings) +
  `DRONE` stencil, hi-vis orange corner caps (Drone Crate, T-053: the car becomes a hover drone).

Run via: ./scripts/build-assets.sh crates   (CARWARS_PREVIEW=<dir> renders, CARWARS_ONLY=a,b)
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

import bpy

import _mesh_kit as mk
from _blender_common import out_dir, reset_scene

SIZE = 1.0
H = SIZE / 2
FRAME = 0.11      # edge beam width
PLANK_T = 0.03    # plank thickness
CRATE_TRI_BUDGET = 8000  # prop budget (tools/assets/README.md)

# crate id: (plank material, frame material, stencil material, emblem, label)
CRATES = {
    "weapon_crate": ("wood", "wood_dark", "stencil", "?", "WEAPONS"),
    "repair_crate": ("crate_green", "crate_green_dark", "stencil", "cross", "REPAIR"),
    "special_crate": ("crate_green", "crate_green_dark", "gold", "star", "SPECIAL"),
    "drone_crate": ("drone_blue", "drone_navy", "stencil", "drone", "DRONE"),
}
# Crate id -> material of the corner caps.
CORNER_CAPS = {"special_crate": "gold", "drone_crate": "hivis"}
EXTRA_MATS = {
    "wood": ((0.40, 0.25, 0.12), 0.0, 0.8),
    "wood_dark": ((0.22, 0.13, 0.06), 0.0, 0.85),
    "crate_green": ((0.20, 0.30, 0.14), 0.05, 0.7),
    "crate_green_dark": ((0.12, 0.19, 0.09), 0.05, 0.75),
    "stencil": ((0.88, 0.86, 0.80), 0.0, 0.8),
    "gold": ((1.0, 0.74, 0.2), 0.35, 0.35),
    "drone_blue": ((0.07, 0.33, 0.60), 0.05, 0.6),
    "drone_navy": ((0.04, 0.09, 0.19), 0.1, 0.65),
    "hivis": ((1.0, 0.42, 0.04), 0.1, 0.5),
}


def _materials():
    mats = mk.make_materials()
    for name, (rgb, metal, rough) in EXTRA_MATS.items():
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes["Principled BSDF"]
        bsdf.inputs["Base Color"].default_value = (*rgb, 1.0)
        bsdf.inputs["Metallic"].default_value = metal
        bsdf.inputs["Roughness"].default_value = rough
        mats[name] = mat
    return mats


def _text(body, size, mats, mat_name, bold=0.0, res=2):
    """Flat stencil text (extruded a little) lying in the XZ plane, facing -Y, centred."""
    bpy.ops.object.text_add()
    t = bpy.context.active_object
    t.data.body = body
    t.data.align_x = "CENTER"
    t.data.align_y = "CENTER"
    t.data.size = size
    t.data.extrude = 0.004
    t.data.resolution_u = res
    t.data.offset = bold  # thickens the strokes into a chunky stencil
    bpy.ops.object.convert(target="MESH")
    t.data.materials.clear()
    t.data.materials.append(mats[mat_name])
    t.rotation_euler = (math.pi / 2, 0.0, 0.0)
    return t


def _star(mats, mat_name, r=0.25):
    pts = []
    for k in range(10):
        a = math.pi / 2 + k * math.pi / 5
        rr = r if k % 2 == 0 else r * 0.42
        pts.append((rr * math.cos(a), rr * math.sin(a)))
    import bmesh
    bm = bmesh.new()
    front = [bm.verts.new((x, -0.004, z)) for x, z in pts]
    back = [bm.verts.new((x, 0.0, z)) for x, z in pts]
    c0, c1 = bm.verts.new((0, -0.004, 0)), bm.verts.new((0, 0, 0))
    for i in range(10):
        j = (i + 1) % 10
        bm.faces.new((c0, front[i], front[j]))
        bm.faces.new((c1, back[j], back[i]))
        bm.faces.new((front[i], back[i], back[j], front[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return mk.new_object("star", bm, [mat_name], mats)


def _ring(mats, mat_name, cx, cz, r_out, r_in, n=16):
    """Flat one-sided annulus (rotor guard) in the XZ plane facing -Y, like the stencil text."""
    import bmesh
    bm = bmesh.new()
    v = [bm.verts.new((cx + r * math.cos(2 * math.pi * k / n), -0.004,
                       cz + r * math.sin(2 * math.pi * k / n))) for r in (r_out, r_in) for k in range(n)]
    for k in range(n):
        j = (k + 1) % n
        bm.faces.new((v[k], v[n + k], v[n + j], v[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:  # face -Y (outward), like the other markings
        if f.normal.y > 0:
            f.normal_flip()
    return mk.new_object("ring", bm, [mat_name], mats)


def _drone(mats, mat_name):
    """Quadcopter seen from above: body, two crossed arms, four rotor rings with hubs and blades."""
    arm = 0.2   # rotor centre offset from the middle (x and z)
    parts = [mk.box("drone_body", (0, -0.002, 0), (0.15, 0.004, 0.15), mats, mat_name),
             mk.box("drone_arm1", (0, -0.002, 0), (0.6, 0.004, 0.045), mats, mat_name,
                    rot=(0.0, math.pi / 4, 0.0)),
             mk.box("drone_arm2", (0, -0.002, 0), (0.6, 0.004, 0.045), mats, mat_name,
                    rot=(0.0, -math.pi / 4, 0.0))]
    for sx in (-1, 1):
        for sz in (-1, 1):
            cx, cz = sx * arm, sz * arm
            parts.append(_ring(mats, mat_name, cx, cz, 0.125, 0.1))
            parts.append(mk.box("drone_blade", (cx, -0.002, cz), (0.19, 0.004, 0.03), mats,
                                mat_name, rot=(0.0, sx * sz * 0.5, 0.0)))
    return parts


def _emblem(kind, mats, mat_name):
    if kind == "drone":
        return _drone(mats, mat_name)
    if kind == "cross":
        return [mk.box("cross_v", (0, -0.002, 0.0), (0.14, 0.004, 0.44), mats, mat_name),
                mk.box("cross_h", (0, -0.002, 0.0), (0.44, 0.004, 0.14), mats, mat_name)]
    if kind == "star":
        s = _star(mats, mat_name)
        return [s]
    return [_text(kind, 0.62, mats, mat_name, 0.014, res=5)]


def _face(mats, plank, frame, stencil, emblem, label, top):
    """One crate side built facing -Y at y = -H; returns parts (world space, unbaked)."""
    p = []
    inner = SIZE - 2 * FRAME
    n = 4
    gap = 0.012
    w = (inner - gap * (n - 1)) / n
    for i in range(n):  # horizontal planks
        z = -inner / 2 + w / 2 + i * (w + gap)
        p.append(mk.box("plank", (0, -H + PLANK_T / 2, z), (inner + 0.02, PLANK_T, w), mats, plank,
                        0.004))
    # Diagonal brace (behind the markings), clipped inside the frame.
    diag = math.hypot(inner, inner) - 0.06
    p.append(mk.box("brace", (0, -H - 0.004, 0), (diag, PLANK_T, 0.1), mats, frame, 0.006,
                    rot=(0.0, math.atan2(inner, inner), 0.0)))
    y_mark = -H - 0.022
    for part in (_emblem(emblem, mats, stencil) if emblem else []):
        part.location.y += y_mark
        if not top:
            part.location.z += 0.05
        p.append(part)
    if not top:
        t = _text(label, 0.1, mats, stencil, 0.004)
        t.location = (0, y_mark, -0.3)
        p.append(t)
    return p


def _frame(mats, frame):
    p = []
    L = SIZE + 0.01
    o = H - FRAME / 2 + 0.012
    for a in (-1, 1):
        for b in (-1, 1):
            p.append(mk.box("ex", (0, a * o, b * o), (L, FRAME, FRAME), mats, frame, 0.012))
            p.append(mk.box("ey", (a * o, 0, b * o), (FRAME, L, FRAME), mats, frame, 0.012))
            p.append(mk.box("ez", (a * o, b * o, 0), (FRAME, FRAME, L), mats, frame, 0.012))
    return p


def build_crate(crate_id, out):
    reset_scene()
    mats = _materials()
    plank, frame, stencil, emblem, label = CRATES[crate_id]
    parts = [mk.box("core", (0, 0, 0), (SIZE - 0.04,) * 3, mats, "trim_black")]
    parts += _frame(mats, frame)
    # Four sides (rotate a -Y face about Z) + top / bottom (rotate about X).
    rots = [(0, 0, 0), (0, 0, math.pi / 2), (0, 0, math.pi), (0, 0, -math.pi / 2),
            (math.pi / 2, 0, 0), (-math.pi / 2, 0, 0)]
    for k, rot in enumerate(rots):
        if k == 5:  # bottom: planks only, never seen
            face = _face(mats, plank, frame, stencil, None, label, top=True)
        else:
            face = _face(mats, plank, frame, stencil, emblem, label, top=k >= 4)
        mk.bake_transforms(face)
        obj = mk.join(face, f"face{k}")
        obj.rotation_euler = rot
        parts.append(obj)
    if crate_id in CORNER_CAPS:  # gold / hi-vis corner caps
        for x in (-1, 1):
            for y in (-1, 1):
                for z in (-1, 1):
                    parts.append(mk.box("cap", (x * (H - 0.03), y * (H - 0.03), z * (H - 0.03)),
                                        (0.15, 0.15, 0.15), mats, CORNER_CAPS[crate_id], 0.02))
    mk.bake_transforms(parts)
    crate = mk.join(parts, "crate")
    mk.shade_sharp(crate, 40.0)
    tris = mk.triangle_count(crate)
    if tris > CRATE_TRI_BUDGET:
        raise SystemExit(f"{crate_id}: {tris} triangles > budget {CRATE_TRI_BUDGET}")
    bpy.ops.object.select_all(action="DESELECT")
    crate.select_set(True)
    path = os.path.join(out, f"{crate_id}.glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True,
                              export_apply=True, export_yup=True, export_extras=False)
    print(f"generated {path} ({tris} triangles)")
    preview = os.environ.get("CARWARS_PREVIEW")
    if preview:
        from _preview import render_views
        render_views(os.path.join(preview, crate_id), 0.0, 3.2)


def main():
    out = out_dir()
    only = os.environ.get("CARWARS_ONLY")
    for crate_id in CRATES:
        if only and crate_id not in only.split(","):
            continue
        build_crate(crate_id, out)


main()
