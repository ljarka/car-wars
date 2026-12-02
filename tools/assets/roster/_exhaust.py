"""Rear boost exhaust tailpipes + exact `exhaust_l` / `exhaust_r` nozzle markers for all 5 cars.

In Blender space rear is +Y, left is +X, right is -X. Each car gets twin visible tailpipes under
its rear bumper / chassis with `exhaust_l` and `exhaust_r` Empty markers placed at the exact pipe
openings so `CarVfx` emits boost flames directly from the pipes regardless of car size or scale.
"""
import bpy

import _mesh_kit as mk

# car_id -> (x_offset, y_start, y_end, z_start, z_end, radius, tip_radius)
EXHAUST_SPECS = {
    "prototype": (0.40, 1.05, 1.42, 0.25, 0.27, 0.045, 0.055),
    "interceptor": (0.42, 1.32, 1.74, 0.25, 0.28, 0.048, 0.060),
    "bruiser": (0.46, 1.05, 1.50, 0.46, 0.48, 0.052, 0.064),
    "crusher": (0.46, 1.20, 1.72, 0.30, 0.32, 0.062, 0.076),
    "viper": (0.26, 0.85, 1.32, 0.40, 0.43, 0.046, 0.058),
}


def build_exhausts(car_id, mats):
    """Returns (mesh_parts_for_body, [exhaust_l_empty, exhaust_r_empty])."""
    spec = EXHAUST_SPECS.get(car_id)
    if spec is None:
        return [], []
    xo, y0, y1, z0, z1, rad, tip_r = spec
    parts = []
    markers = []
    for side, sx in (("l", 1.0), ("r", -1.0)):
        x = sx * xo
        parts.append(mk.tube(f"tailpipe_{side}", (x, y0, z0), (x, y1 - 0.08, z1),
                             rad, mats, "steel", 12))
        parts.append(mk.tube(f"tailtip_{side}", (x, y1 - 0.10, z1), (x, y1, z1),
                             tip_r, mats, "chrome", 14))
        parts.append(mk.cylinder(f"tailbore_{side}", (x, y1 + 0.002, z1),
                                 rad * 0.82, 0.015, mats, "trim_black", "Y", 12))
        empty = bpy.data.objects.new(f"exhaust_{side}", None)
        empty.location = (x, y1 + 0.03, z1)
        bpy.context.scene.collection.objects.link(empty)
        markers.append(empty)
    return parts, markers
