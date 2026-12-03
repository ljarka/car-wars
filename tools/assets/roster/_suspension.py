"""Visible wheel suspension for every roster car: helical coilover shock absorbers (chrome damper
rod, damper body, spring perches, coiled spring), upper/lower wishbone A-arms, drive axles with
CV boots, steering knuckles, and a central differential housing on lifted trucks.

All geometry stays inboard of the tyre sidewall and outboard of the wheel-well inner wall where
visible, so wheels never look disconnected from the chassis and never clip while steering.
"""
import math

import bmesh
import mathutils

import _mesh_kit as mk


def _coil_spring(name, p0, p1, coil_r, wire_r, turns, mats, mat_name, steps_per_turn=8,
                 ring_segs=5):
    """Swept 3D helical coil spring from `p0` to `p1` (low-poly, crisp silhouette)."""
    a = mathutils.Vector(p0)
    b = mathutils.Vector(p1)
    axis = b - a
    length = axis.length
    if length < 1e-4:
        return None
    u = axis.normalized()
    ref = mathutils.Vector((1.0, 0.0, 0.0)) if abs(u.x) < 0.8 else mathutils.Vector((0.0, 1.0, 0.0))
    n1 = u.cross(ref).normalized()
    n2 = u.cross(n1).normalized()

    total_steps = turns * steps_per_turn
    centers = []
    for i in range(total_steps + 1):
        t = i / total_steps
        ang = 2.0 * math.pi * turns * t
        c = a + u * (t * length) + (n1 * math.cos(ang) + n2 * math.sin(ang)) * coil_r
        centers.append(c)

    bm = bmesh.new()
    rings = []
    for i, c in enumerate(centers):
        if i == 0:
            tang = (centers[1] - centers[0]).normalized()
        elif i == len(centers) - 1:
            tang = (centers[-1] - centers[-2]).normalized()
        else:
            tang = (centers[i + 1] - centers[i - 1]).normalized()
        radial = (c - (a + u * (c - a).dot(u))).normalized()
        binorm = tang.cross(radial).normalized()
        ring = []
        for s in range(ring_segs):
            phi = 2.0 * math.pi * s / ring_segs
            pt = c + (radial * math.cos(phi) + binorm * math.sin(phi)) * wire_r
            ring.append(bm.verts.new(pt))
        rings.append(ring)

    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        for s in range(ring_segs):
            sn = (s + 1) % ring_segs
            bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return mk.new_object(name, bm, [mat_name], mats)


def _lerp3(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)


def build_suspension(car_id, spec, mats):
    """Returns suspension mesh parts for all 4 wheels of `car_id`."""
    parts = []
    wz = spec["wheel_z"]
    wx = spec["wheel_x"]
    has_arch = spec.get("arch_radius", 0.0) > 0.0
    arch_r = spec.get("arch_radius", 0.38)
    wall_x = spec.get("arch_inner_x", 0.36)
    is_truck = car_id in ("crusher", "bruiser")
    spring_mat = "paint_yellow"
    arm_mat = "chrome" if car_id in ("viper", "prototype", "interceptor") else "steel"

    for front in (True, False):
        y = spec["front_axle_y"] if front else spec["rear_axle_y"]
        tyre_w = spec["front_tyre_w"] if front else spec["rear_tyre_w"]
        tire_in_x = wx - tyre_w * 0.50
        hub_x_abs = wx - 0.04

        if is_truck:
            # Solid axle beam + central differential housing connecting left & right wheels.
            parts.append(mk.tube("axle_beam", (-hub_x_abs, y, wz),
                                 (hub_x_abs, y, wz), 0.044, mats, "steel", 4))
            parts.append(mk.box("diff_case", (0.0, y, wz), (0.17, 0.14, 0.17), mats,
                                "rim_dark", 0.0))

        for sx in (1.0, -1.0):
            inner_x = sx * min(0.26, wall_x - 0.08)
            hub_x = sx * hub_x_abs
            knuckle_x = sx * (tire_in_x - 0.01)

            if is_truck:
                # Solid-axle trucks use a beefy radius arm + upright knuckle instead of A-arms.
                arm_y = y + (0.28 if front else -0.28)
                parts.append(mk.tube("radius_arm", (sx * 0.34, arm_y, wz + 0.08),
                                     (knuckle_x, y, wz - 0.03), 0.026, mats, "steel", 4))
            else:
                # Independent suspension: drive half-shaft, CV boot, upper & lower wishbone A-arms.
                parts.append(mk.tube("halfshaft", (inner_x, y, wz + 0.02), (hub_x, y, wz),
                                     0.028, mats, "steel", 5))
                parts.append(mk.tube("cv_outer", _lerp3((inner_x, y, wz + 0.02), (hub_x, y, wz), 0.68),
                                     _lerp3((inner_x, y, wz + 0.02), (hub_x, y, wz), 0.84),
                                     0.044, mats, "trim_black", 5))
                parts.append(mk.tube("lca_f", (inner_x, y - 0.13, wz - 0.04),
                                     (knuckle_x, y, wz - 0.05), 0.022, mats, arm_mat, 4))
                parts.append(mk.tube("lca_r", (inner_x, y + 0.13, wz - 0.04),
                                     (knuckle_x, y, wz - 0.05), 0.022, mats, arm_mat, 4))
                parts.append(mk.tube("uca_f", (inner_x, y - 0.10, wz + 0.14),
                                     (knuckle_x * 0.96, y, wz + 0.13), 0.018, mats, arm_mat, 4))
                parts.append(mk.tube("uca_r", (inner_x, y + 0.10, wz + 0.14),
                                     (knuckle_x * 0.96, y, wz + 0.13), 0.018, mats, arm_mat, 4))
                parts.append(mk.tube("upright", (knuckle_x, y, wz - 0.06),
                                     (knuckle_x * 0.96, y, wz + 0.14), 0.032, mats, "rim_dark", 4))

            # Coilover shock absorber positioned cleanly in the visible wheel-arch opening.
            if not has_arch:
                # Open-wheel buggy (Viper): dramatic outboard angled coilovers.
                p0 = (sx * 0.56, y, wz + 0.04)
                p1 = (sx * 0.39, y + (0.04 if front else -0.04), 0.64 if front else 0.68)
                coil_r, wire_r = 0.044, 0.014
            else:
                y_off = (0.20 if is_truck else 0.16) * (1.0 if front else -1.0)
                x_bot = sx * max(wall_x + 0.06, tire_in_x + 0.02)
                x_top = sx * max(wall_x + 0.10, wx - 0.05)
                p0 = (x_bot, y + y_off * 0.65, wz + 0.02)
                p1 = (x_top, y + y_off, wz + arch_r + 0.03)
                coil_r, wire_r = (0.052, 0.016) if is_truck else (0.046, 0.014)

            # Chrome piston rod + lower damper cylinder.
            parts.append(mk.tube("shock_rod", p0, p1, 0.018, mats, "chrome", 4))
            parts.append(mk.tube("shock_body", p0, _lerp3(p0, p1, 0.32), 0.038, mats,
                                 "rim_dark", 4))

            # Helical coil spring around the chrome rod.
            coil = _coil_spring("coil_spring", _lerp3(p0, p1, 0.30), _lerp3(p0, p1, 0.90),
                                coil_r, wire_r, 4, mats, spring_mat, steps_per_turn=4, ring_segs=3)
            if coil is not None:
                parts.append(coil)

    return parts
