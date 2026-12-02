"""Vigilante 8 / 1970s bespoke vehicle liveries (skull, stunt star, hot-rod flames, graffiti/hazard,
viper bolts) generated procedurally with numpy SDFs and shrinkwrapped onto each car's body panels.

Because decals are shrinkwrapped onto the body shell and joined into `body` BEFORE
`add_dent_shape_keys()`, they crumple together with the bodywork across all 5 damage stages while
letting `paint` stay freely tintable for P1/P2 team colors.
"""
import math

import bmesh
import bpy
import numpy as np

from mathutils import Vector

import _mesh_kit as mk

TEX_SIZE = 512


def _grid():
    """Returns (u, v) meshgrid in [-1, 1] x [-1, 1] with +v = top."""
    lin = np.linspace(-1.0, 1.0, TEX_SIZE, dtype=np.float32)
    u, v = np.meshgrid(lin, lin)
    return u, v


def _smooth(d, edge=0.012):
    return np.clip(0.5 - d / edge, 0.0, 1.0)


def _sd_circle(u, v, cx, cy, r):
    return np.sqrt((u - cx) ** 2 + (v - cy) ** 2) - r


def _sd_box(u, v, cx, cy, hx, hy):
    dx = np.abs(u - cx) - hx
    dy = np.abs(v - cy) - hy
    return np.sqrt(np.maximum(dx, 0.0) ** 2 + np.maximum(dy, 0.0) ** 2) + np.minimum(np.maximum(dx, dy), 0.0)


def _sd_star5(u, v, cx, cy, r, rf=0.40):
    """Exact 5-pointed star SDF centered at (cx, cy)."""
    px = u - cx
    py = v - cy
    an = math.pi / 5.0
    en = math.pi / 5.0
    ang = np.arctan2(px, py)
    ang = np.mod(ang + an, 2.0 * an) - an
    rad = np.sqrt(px * px + py * py)
    qx = np.abs(rad * np.sin(ang))
    qy = rad * np.cos(ang)
    # Segment from outer tip (0, r) to inner valley (r*rf*sin(en), r*rf*cos(en))
    ax, ay = 0.0, r
    bx, by = r * rf * math.sin(en), r * rf * math.cos(en)
    ex, ey = bx - ax, by - ay
    wx, wy = qx - ax, qy - ay
    t = np.clip((wx * ex + wy * ey) / (ex * ex + ey * ey), 0.0, 1.0)
    dx, dy = wx - ex * t, wy - ey * t
    dist = np.sqrt(dx * dx + dy * dy)
    cross = ex * wy - ey * wx
    return np.where(cross > 0.0, dist, -dist)


def _blend(rgba, mask, color):
    a = np.clip(mask, 0.0, 1.0)
    for c in range(3):
        rgba[:, :, c] = rgba[:, :, c] * (1.0 - a) + color[c] * a
    rgba[:, :, 3] = np.maximum(rgba[:, :, 3], a)


def _tex_skull():
    """Bruiser: stylized white skull + circular stencil ring + crossed bones."""
    u, v = _grid()
    rgba = np.zeros((TEX_SIZE, TEX_SIZE, 4), dtype=np.float32)
    # Outer distressed stencil ring
    ring = np.abs(_sd_circle(u, v, 0.0, 0.0, 0.84)) - 0.055
    gap = np.abs(np.sin(np.arctan2(v, u) * 3.0 + 0.4)) < 0.14
    ring_m = _smooth(ring) * (~gap).astype(np.float32)
    _blend(rgba, ring_m, (0.06, 0.06, 0.06))
    ring_in = np.abs(_sd_circle(u, v, 0.0, 0.0, 0.84)) - 0.032
    _blend(rgba, _smooth(ring_in) * (~gap).astype(np.float32), (0.94, 0.92, 0.84))

    # Crossed bones behind skull
    for sgn in (-1.0, 1.0):
        ru = u * 0.707 + sgn * v * 0.707
        rv = -sgn * u * 0.707 + v * 0.707
        shaft = _sd_box(ru, rv, 0.0, 0.0, 0.62, 0.065)
        knobs = np.minimum(
            np.minimum(_sd_circle(ru, rv, -0.62, 0.06, 0.075), _sd_circle(ru, rv, -0.62, -0.06, 0.075)),
            np.minimum(_sd_circle(ru, rv, 0.62, 0.06, 0.075), _sd_circle(ru, rv, 0.62, -0.06, 0.075)),
        )
        bone = np.minimum(shaft, knobs)
        _blend(rgba, _smooth(bone - 0.025), (0.05, 0.05, 0.05))
        _blend(rgba, _smooth(bone), (0.92, 0.90, 0.82))

    # Skull cranium + jaw
    cranium = _sd_circle(u, v, 0.0, 0.14, 0.44)
    cheek_l = _sd_circle(u, v, -0.26, -0.14, 0.19)
    cheek_r = _sd_circle(u, v, 0.26, -0.14, 0.19)
    jaw = _sd_box(u, v, 0.0, -0.34, 0.23, 0.16)
    skull = np.minimum(np.minimum(cranium, jaw), np.minimum(cheek_l, cheek_r))
    _blend(rgba, _smooth(skull - 0.035), (0.05, 0.05, 0.05))
    _blend(rgba, _smooth(skull), (0.96, 0.94, 0.88))

    # Eyes, nose, teeth cutouts (dark)
    eye_l = _sd_circle(u * 1.1, v, -0.19, 0.08, 0.13)
    eye_r = _sd_circle(u * 1.1, v, 0.19, 0.08, 0.13)
    nose = np.maximum(_sd_circle(u * 1.4, v, 0.0, -0.13, 0.095), -(v + 0.18))
    cuts = np.minimum(np.minimum(eye_l, eye_r), nose)
    for tx in (-0.12, -0.04, 0.04, 0.12):
        cuts = np.minimum(cuts, _sd_box(u, v, tx, -0.40, 0.016, 0.11))
    # Forehead crack
    crack = _sd_box(u - 0.08 + 0.04 * np.sin(v * 18.0), v, 0.0, 0.42, 0.014, 0.16)
    cuts = np.minimum(cuts, crack)
    _blend(rgba, _smooth(cuts), (0.05, 0.05, 0.05))
    return rgba


def _tex_star():
    """Prototype: 1970s stunt-car white 5-point star in circle + twin racing stripes."""
    u, v = _grid()
    rgba = np.zeros((TEX_SIZE, TEX_SIZE, 4), dtype=np.float32)
    # Horizontal twin racing bars
    bar1 = _sd_box(u, v, 0.0, 0.13, 0.96, 0.055)
    bar2 = _sd_box(u, v, 0.0, -0.13, 0.96, 0.055)
    bars = np.minimum(bar1, bar2)
    _blend(rgba, _smooth(bars - 0.025), (0.06, 0.06, 0.06))
    _blend(rgba, _smooth(bars), (0.96, 0.94, 0.88))

    # Bold black circle + white inner ring + white 5-point star
    disc = _sd_circle(u, v, 0.0, 0.0, 0.64)
    _blend(rgba, _smooth(disc), (0.06, 0.06, 0.06))
    ring = np.abs(_sd_circle(u, v, 0.0, 0.0, 0.56)) - 0.032
    _blend(rgba, _smooth(ring), (0.96, 0.94, 0.88))
    star = _sd_star5(u, v, 0.0, 0.0, 0.50, 0.39)
    _blend(rgba, _smooth(star), (0.98, 0.96, 0.90))
    return rgba


def _tex_flames():
    """Interceptor: classic 3-tone hot-rod flames sweeping front-to-back (+u is rear)."""
    u, v = _grid()
    rgba = np.zeros((TEX_SIZE, TEX_SIZE, 4), dtype=np.float32)
    # 3 flame tongues licking along +u from u=-0.95
    wave = (
        0.26 * np.sin(v * 5.2 + 0.5)
        + 0.16 * np.sin(v * 11.5 - 0.8)
        + 0.08 * np.cos(v * 19.0)
    )
    # Taper envelope so flames peak near center and fade at top/bottom
    env = 1.0 - 0.65 * (v ** 2)
    tip = -0.20 + 0.98 * env + wave * env
    flame_d = (u - tip) * 0.7
    flame_d = np.maximum(flame_d, np.abs(v) - 0.86)
    flame_d = np.maximum(flame_d, -(u + 0.96))

    # Dark outline -> orange-red outer -> gold mid -> bright yellow core
    _blend(rgba, _smooth(flame_d - 0.045, 0.015), (0.08, 0.04, 0.02))
    _blend(rgba, _smooth(flame_d, 0.015), (0.95, 0.24, 0.03))
    _blend(rgba, _smooth(flame_d + 0.11, 0.015), (1.00, 0.62, 0.04))
    _blend(rgba, _smooth(flame_d + 0.24, 0.015), (1.00, 0.93, 0.35))

    # Classic racing number roundel on the rear half ("7"), aspect-corrected for 1.38 x 0.36 quad
    cx, cy, asp = 0.48, 0.0, 1.38 / 0.36
    du = (u - cx) * asp
    dv = v - cy
    disc = np.sqrt(du * du + dv * dv) - 0.64
    _blend(rgba, _smooth(disc - 0.05), (0.06, 0.06, 0.06))
    _blend(rgba, _smooth(disc), (0.96, 0.95, 0.88))
    # Bold "7" in aspect-corrected local coordinates
    top_bar = _sd_box(du, dv, 0.0, 0.27, 0.28, 0.085)
    diag = _sd_box(du * 0.92 - dv * 0.38 - 0.03, dv, 0.0, -0.03, 0.09, 0.34)
    seven = np.minimum(top_bar, diag)
    _blend(rgba, _smooth(seven), (0.08, 0.08, 0.10))
    return rgba


def _tex_graffiti_hazard():
    """Crusher: industrial hazard chevrons + graffiti jaw/X tag + spray splatters."""
    u, v = _grid()
    rgba = np.zeros((TEX_SIZE, TEX_SIZE, 4), dtype=np.float32)
    # Bottom hazard chevron band
    in_band = _sd_box(u, v, 0.0, -0.58, 0.95, 0.24)
    stripe = np.sin((u * 12.0 + v * 6.0) * math.pi)
    _blend(rgba, _smooth(in_band - 0.02), (0.05, 0.05, 0.05))
    _blend(rgba, _smooth(in_band) * (stripe > 0.0).astype(np.float32), (0.98, 0.78, 0.06))
    _blend(rgba, _smooth(in_band) * (stripe <= 0.0).astype(np.float32), (0.07, 0.07, 0.07))

    # Graffiti giant "X" slash + red/white jagged shark teeth mouth in upper zone
    # Bold tilted X bars with spray splatter dots
    for sgn in (-1.0, 1.0):
        ru = (u + 0.38) * 0.78 + sgn * (v - 0.20) * 0.62
        rv = -sgn * (u + 0.38) * 0.62 + (v - 0.20) * 0.78
        bar = _sd_box(ru, rv, 0.0, 0.0, 0.42, 0.075)
        _blend(rgba, _smooth(bar - 0.03), (0.04, 0.04, 0.04))
        _blend(rgba, _smooth(bar), (0.94, 0.18, 0.06))

    # Jagged industrial jaw/teeth icon on right half
    mouth = _sd_box(u, v, 0.34, 0.22, 0.46, 0.28)
    _blend(rgba, _smooth(mouth - 0.03), (0.05, 0.05, 0.05))
    _blend(rgba, _smooth(mouth), (0.12, 0.04, 0.04))
    tooth_wave = np.abs(np.mod((u - 0.34) * 7.5 + 0.5, 1.0) - 0.5) * 0.32
    upper_teeth = (v - 0.22) > (0.24 - tooth_wave)
    lower_teeth = (v - 0.22) < (-0.24 + tooth_wave)
    teeth_m = _smooth(mouth + 0.02) * (upper_teeth | lower_teeth).astype(np.float32)
    _blend(rgba, teeth_m, (0.96, 0.94, 0.86))

    # Graffiti spray dots
    rng = np.random.default_rng(42)
    for _ in range(36):
        sx = float(rng.uniform(-0.88, 0.88))
        sy = float(rng.uniform(-0.22, 0.78))
        sr = float(rng.uniform(0.015, 0.045))
        col = (0.96, 0.94, 0.86) if sr > 0.028 else (0.94, 0.18, 0.06)
        _blend(rgba, _smooth(_sd_circle(u, v, sx, sy, sr)), col)
    return rgba


def _tex_viper_bolts():
    """Viper: aggressive black & yellow desert lightning bolts + fangs."""
    u, v = _grid()
    rgba = np.zeros((TEX_SIZE, TEX_SIZE, 4), dtype=np.float32)
    # Sharp diagonal jagged bolt sweeping across panel
    zig = 0.24 * np.sign(np.sin(u * 6.5)) * (1.0 - np.abs(np.mod(u * 2.1, 1.0) - 0.5) * 1.6)
    bolt = np.abs(v - zig) - (0.22 * (1.0 - 0.45 * np.abs(u)))
    bolt = np.maximum(bolt, np.abs(u) - 0.92)
    _blend(rgba, _smooth(bolt - 0.06, 0.012), (0.05, 0.05, 0.05))
    _blend(rgba, _smooth(bolt, 0.012), (1.00, 0.84, 0.08))
    _blend(rgba, _smooth(bolt + 0.075, 0.012), (0.98, 0.97, 0.90))
    return rgba


TEX_BUILDERS = {
    "bruiser": _tex_skull,
    "prototype": _tex_star,
    "interceptor": _tex_flames,
    "crusher": _tex_graffiti_hazard,
    "viper": _tex_viper_bolts,
}


def _make_livery_material(car_id):
    rgba = TEX_BUILDERS[car_id]()
    img = bpy.data.images.new(f"livery_{car_id}", width=TEX_SIZE, height=TEX_SIZE, alpha=True)
    # Flip Y so v=+1 is top in Blender UV space
    flat = np.ascontiguousarray(rgba, dtype=np.float32).ravel()
    img.pixels.foreach_set(flat)
    img.pack()

    mat = bpy.data.materials.new(f"livery_{car_id}")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = 0.36
    bsdf.inputs["Metallic"].default_value = 0.05
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.extension = "CLIP"
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    # Hard alpha scissor via Greater Than so Forward Mobile never has alpha-sorting glitches
    gt = nt.nodes.new("ShaderNodeMath")
    gt.operation = "GREATER_THAN"
    gt.inputs[1].default_value = 0.45
    nt.links.new(tex.outputs["Alpha"], gt.inputs[0])
    nt.links.new(gt.outputs["Value"], bsdf.inputs["Alpha"])
    if hasattr(mat, "blend_method"):
        mat.blend_method = "CLIP"
    if hasattr(mat, "alpha_threshold"):
        mat.alpha_threshold = 0.45
    return mat


def _decal_quad(name, target, mat, origin, u_vec, v_vec, axis, out_dir, segs=6, offset=0.010):
    """Creates a subdivided UV quad facing `out_dir` and shrinkwraps it onto `target`."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    verts = []
    for iy in range(segs + 1):
        row = []
        ty = iy / segs
        for ix in range(segs + 1):
            tx = ix / segs
            pos = (
                origin[0] + u_vec[0] * (tx - 0.5) + v_vec[0] * (ty - 0.5),
                origin[1] + u_vec[1] * (tx - 0.5) + v_vec[1] * (ty - 0.5),
                origin[2] + u_vec[2] * (tx - 0.5) + v_vec[2] * (ty - 0.5),
            )
            row.append(bm.verts.new(pos))
        verts.append(row)
    out_v = Vector(out_dir)
    for iy in range(segs):
        for ix in range(segs):
            v00, v10 = verts[iy][ix], verts[iy][ix + 1]
            v11, v01 = verts[iy + 1][ix + 1], verts[iy + 1][ix]
            face = bm.faces.new((v00, v10, v11, v01))
            uvs = (
                (ix / segs, iy / segs),
                ((ix + 1) / segs, iy / segs),
                ((ix + 1) / segs, (iy + 1) / segs),
                (ix / segs, (iy + 1) / segs),
            )
            for loop, uv in zip(face.loops, uvs):
                loop[uv_layer].uv = uv
    bm.normal_update()
    bm.faces.ensure_lookup_table()
    if bm.faces and bm.faces[0].normal.dot(out_v) < 0.0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bm.normal_update()
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)

    mod = obj.modifiers.new("wrap", "SHRINKWRAP")
    mod.wrap_method = "PROJECT"
    mod.use_project_x = axis == "X"
    mod.use_project_y = axis == "Y"
    mod.use_project_z = axis == "Z"
    mod.use_positive_direction = True
    mod.use_negative_direction = True
    mod.target = target
    mod.offset = offset
    mk.apply_modifiers(obj)
    return obj


def build_livery_decals(car_id, target_shell):
    """Builds shrinkwrapped livery decals for `car_id` onto `target_shell`."""
    if car_id not in TEX_BUILDERS:
        return []
    mat = _make_livery_material(car_id)
    decals = []

    if car_id == "bruiser":
        # Big skull on hood + smaller skull on both doors
        decals.append(_decal_quad("liv_hood", target_shell, mat,
                                  (0.0, -0.82, 1.30), (0.86, 0.0, 0.0), (0.0, -0.76, 0.0), "Z", (0, 0, 1)))
        for sx in (-1.0, 1.0):
            decals.append(_decal_quad(f"liv_door_{sx}", target_shell, mat,
                                      (sx * 1.10, -0.02, 0.78), (0.0, 0.56 * (-sx), 0.0), (0.0, 0.0, 0.42),
                                      "X", (sx, 0, 0)))
    elif car_id == "prototype":
        # Symmetrical 1:1 stunt star on both doors + roof
        decals.append(_decal_quad("liv_roof", target_shell, mat,
                                  (0.0, 0.16, 1.35), (0.42, 0.0, 0.0), (0.0, -0.42, 0.0), "Z", (0, 0, 1)))
        for sx in (-1.0, 1.0):
            decals.append(_decal_quad(f"liv_door_{sx}", target_shell, mat,
                                      (sx * 1.10, 0.02, 0.48), (0.0, 0.40, 0.0), (0.0, 0.0, 0.40),
                                      "X", (sx, 0, 0)))
    elif car_id == "interceptor":
        # Hot-rod flames + number roundel along both flanks
        for sx in (-1.0, 1.0):
            decals.append(_decal_quad(f"liv_side_{sx}", target_shell, mat,
                                      (sx * 1.10, -0.22, 0.48), (0.0, 1.38, 0.0), (0.0, 0.0, 0.36),
                                      "X", (sx, 0, 0), segs=10))
    elif car_id == "crusher":
        # Graffiti + hazard chevrons on both huge container sides
        for sx in (-1.0, 1.0):
            decals.append(_decal_quad(f"liv_cont_{sx}", target_shell, mat,
                                      (sx * 1.25, 0.42, 1.30), (0.0, 1.72, 0.0), (0.0, 0.0, 0.74),
                                      "X", (sx, 0, 0), segs=8, offset=0.042))
    elif car_id == "viper":
        # Desert viper lightning bolts on both tub sides + hood nose
        decals.append(_decal_quad("liv_nose", target_shell, mat,
                                  (0.0, -0.92, 0.90), (0.52, 0.0, 0.0), (0.0, -0.52, 0.0), "Z", (0, 0, 1)))
        for sx in (-1.0, 1.0):
            decals.append(_decal_quad(f"liv_side_{sx}", target_shell, mat,
                                      (sx * 0.95, -0.05, 0.44), (0.0, 1.35, 0.0), (0.0, 0.0, 0.22),
                                      "X", (sx, 0, 0), segs=8))
    return decals
