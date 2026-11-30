"""Stratified desert rock formations (look round 2): stacked cliff bands with ledges, a talus
skirt and a flat cap — mesa, butte, spire (hoodoo with a wider cap rock) and ridge. Real-world
metres, origin at the base centre. Material `rock` maps to `assets/look/surface_rock.tres`
(strata shader) on import.
"""
import math

import bmesh

import _mesh_kit as mk


def _shape_noise(rnd, n, lobes=4, amp=0.18):
    """Smooth closed radial profile: a few random harmonics."""
    harm = [(rnd.uniform(0.3, 1.0) / (k + 1), rnd.uniform(0, 2 * math.pi), k + 1)
            for k in range(lobes)]
    out = []
    for i in range(n):
        a = 2 * math.pi * i / n
        v = sum(w * math.sin(f * a + ph) for w, ph, f in harm)
        out.append(1.0 + amp * v)
    return out


def formation(name, rnd, mats, radius, height, bands, n=40, ellipse=(1.0, 1.0),
              band_taper=0.94, ledge=0.88, skirt=1.35, cap=1.0):
    base_shape = _shape_noise(rnd, n)
    bm = bmesh.new()
    rings = []

    def ring(z, scale, jitter=0.04, zj=0.0):
        pts = []
        for i in range(n):
            a = 2 * math.pi * i / n
            r = radius * scale * base_shape[i] * (1.0 + rnd.uniform(-jitter, jitter))
            pts.append(bm.verts.new((r * math.cos(a) * ellipse[0], r * math.sin(a) * ellipse[1],
                                     max(0.0, z + rnd.uniform(-zj, zj)))))
        rings.append(pts)

    ring(-0.3, skirt, 0.06)                          # talus skirt buried slightly
    ring(height * 0.10, 1.04, 0.05, height * 0.015)
    z, scale = height * 0.10, 1.0
    band_h = height * 0.9 / bands
    for b in range(bands):
        h = band_h * rnd.uniform(0.75, 1.25)
        if b == bands - 1:
            h = height - z
        ring(z + h * 0.5, scale * rnd.uniform(0.97, 1.02), 0.05, h * 0.06)
        z += h
        last = b == bands - 1
        top_scale = scale * band_taper * (cap if last else 1.0)
        ring(z, top_scale, 0.04, 0.0 if last else h * 0.05)
        if not last:
            scale = top_scale * rnd.uniform(ledge - 0.03, ledge + 0.03)
            ring(z + 0.05, scale, 0.03)
    if cap > 1.0:                                     # cap rock overhang lip
        ring(z + 0.4, scale * band_taper * cap * 0.97, 0.03)
    top = bm.verts.new((0.0, 0.0, rings[-1][0].co.z + 0.2))
    for a_ring, b_ring in zip(rings, rings[1:]):
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((a_ring[i], a_ring[j], b_ring[j], b_ring[i]))
    for i in range(n):
        bm.faces.new((rings[-1][i], rings[-1][(i + 1) % n], top))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj = mk.new_object(name, bm, ["rock"], mats)
    mk.shade_sharp(obj, 28.0)
    return obj


FORMATIONS = {
    # name: (seed, radius, height, bands, extra kwargs)
    "mesa_wide": (11, 16.0, 15.0, 4, {"ellipse": (1.4, 0.9)}),
    "mesa_tall": (23, 10.0, 22.0, 5, {"ellipse": (1.1, 0.95)}),
    "butte": (37, 6.5, 18.0, 4, {"band_taper": 0.95, "ledge": 0.9}),
    "spire": (41, 3.0, 16.0, 5, {"band_taper": 0.9, "ledge": 0.86, "skirt": 1.8, "cap": 1.45}),
    "ridge": (53, 9.0, 8.0, 3, {"ellipse": (2.6, 0.7), "skirt": 1.5}),
}
