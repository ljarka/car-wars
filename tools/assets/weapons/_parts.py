"""Shared weapon-kit parts (tools/assets/weapons). Blender Z-up; weapons face +Y (exported as
Godot -Z = car forward); z = 0 is the car surface the mount plate rests on."""
import math

import _mesh_kit as mk


def bolts(name, points, mats, radius=0.016, z=0.0, mat="chrome"):
    """Hex bolt heads (6-sided caps) standing on z at each (x, y)."""
    return [mk.cylinder(f"{name}{i}", (x, y, z + 0.006), radius, 0.012, mats, mat, axis="Z",
                        segments=6) for i, (x, y) in enumerate(points)]


def plate(name, center, size, mats, mat="steel", bevel=0.008):
    return mk.box(name, center, size, mats, mat, bevel)


def ring_y(name, y, r_out, r_in, length, mats, mat, cx=0.0, cz=0.0, seg=20):
    """Hollow ring along the Y axis (muzzle rims, tube collars)."""
    h = length / 2
    profile = [(r_in, y - h), (r_out, y - h), (r_out, y + h), (r_in, y + h), (r_in, y - h)]
    return mk.lathe(name, profile, seg, mats, mat, axis="Y", center=(cx, 0.0, cz))


def fins_y(name, cx, cy, cz, radius, span, chord, thick, mats, mat, count=4, phase=45.0):
    """`count` flat fins radiating from an axis parallel to Y through (cx, cz)."""
    out = []
    for k in range(count):
        a = math.radians(phase + k * 360.0 / count)
        d = radius + span / 2
        c = (cx + d * math.cos(a), cy, cz - d * math.sin(a))
        out.append(mk.box(f"{name}{k}", c, (span, chord, thick), mats, mat, 0.0, rot=(0.0, a, 0.0)))
    return out


def missile_y(name, cx, cy, cz, length, radius, mats, body="missile_white", nose="warhead"):
    """A finned missile along +Y centred at (cx, cy, cz): body, nose cone, band, fins, nozzle."""
    y0 = cy - length / 2
    nose_start = y0 + length * 0.72
    body_prof = [(0.0, y0 + 0.01), (radius * 0.7, y0), (radius, y0 + 0.03), (radius, nose_start),
                 (0.0, nose_start)]
    nose_prof = [(radius, nose_start), (radius * 0.92, nose_start + length * 0.08),
                 (radius * 0.6, nose_start + length * 0.18), (radius * 0.22, y0 + length * 0.985),
                 (0.0, y0 + length)]
    parts = [
        mk.lathe(f"{name}_body", body_prof, 16, mats, body, axis="Y", center=(cx, 0.0, cz)),
        mk.lathe(f"{name}_nose", nose_prof, 16, mats, nose, axis="Y", center=(cx, 0.0, cz)),
        ring_y(f"{name}_band", nose_start - length * 0.06, radius * 1.02, radius * 0.9,
               length * 0.04, mats, "paint_yellow", cx, cz, 16),
        mk.cylinder(f"{name}_nozzle", (cx, y0 - 0.012, cz), radius * 0.55, 0.03, mats,
                    "trim_black", axis="Y", segments=12),
    ]
    parts += fins_y(f"{name}_fin", cx, y0 + length * 0.1, cz, radius * 0.9, radius * 1.3,
                    length * 0.16, 0.006, mats, body)
    parts += fins_y(f"{name}_can", cx, nose_start - length * 0.12, cz, radius * 0.9,
                    radius * 0.6, length * 0.07, 0.005, mats, body)
    return parts


def hazard_band(name, x0, x1, y, z0, z1, mats, n=6):
    """Yellow/black hazard stripes across a -Y facing panel (y = panel face)."""
    out = []
    w = (x1 - x0) / n
    for i in range(n):
        mat = "paint_yellow" if i % 2 == 0 else "trim_black"
        out.append(mk.box(f"{name}{i}", (x0 + w * (i + 0.5), y, (z0 + z1) / 2),
                          (w, 0.008, z1 - z0), mats, mat, 0.0))
    return out
