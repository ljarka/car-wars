"""Cabin interior seen through the tinted glass (T-043): two bucket seats with headrests, a dash
and a steering wheel on the driver's (left, +X) side. Sized from the car's `greenhouse` spec so it
fits under every roof; cars without a greenhouse (viper) model their own cockpit.
"""
import math

import _mesh_kit as mk


def build_interior(spec, mats):
    g = spec.get("greenhouse")
    if not g:
        return []
    zb, h = g["z_base"], g["z_roof"] - g["z_base"]
    b0, b1, _b2 = g["y_base"]
    w = g["w_base"]
    seat_y = b0 + (b1 - b0) * 0.66
    p = []
    for sx in (1.0, -1.0):
        x = sx * w * 0.46
        p.append(mk.box("seat", (x, seat_y - 0.06, zb + 0.04), (0.26, 0.26, 0.06), mats,
                        "trim_black", 0.02))
        p.append(mk.box("seat_back", (x, seat_y + 0.07, zb + h * 0.34), (0.26, 0.07, h * 0.56),
                        mats, "trim_black", 0.025, rot=(-0.16, 0.0, 0.0)))
        p.append(mk.box("headrest", (x, seat_y + 0.11, zb + h * 0.72), (0.15, 0.06, h * 0.16),
                        mats, "trim_black", 0.02))
    dash_y = b0 + (b1 - b0) * 0.10
    p.append(mk.box("dash", (0.0, dash_y, zb + h * 0.16), (2 * w * 0.86, 0.16, h * 0.26), mats,
                    "trim_black", 0.03))
    wheel_y = b0 + (b1 - b0) * 0.30
    p.append(mk.cylinder("steering", (w * 0.46, wheel_y, zb + h * 0.40), min(0.11, h * 0.3),
                         0.025, mats, "trim_black", "Y", 18))
    p.append(mk.cylinder("steering_hub", (w * 0.46, wheel_y + 0.015, zb + h * 0.40), 0.03, 0.02,
                         mats, "chrome", "Y", 10))
    p.append(mk.tube("column", (w * 0.46, wheel_y, zb + h * 0.40),
                     (w * 0.46, dash_y, zb + h * 0.20), 0.018, mats, "trim_black", 6))
    return p


def build_wipers(spec, mats):
    """Two wiper arms resting at the foot of the windshield (T-043)."""
    g = spec.get("greenhouse")
    if not g:
        return []
    b0, r0 = g["y_base"][0], g["y_roof"][0]
    zb, zr = g["z_base"], g["z_roof"]
    dy, dz = r0 - b0, zr - zb
    n = math.hypot(dy, dz)
    t = 0.10
    y = b0 + dy * t - dz / n * 0.014
    z = zb + dz * t + dy / n * 0.014
    slope = math.atan2(dz, dy)
    p = []
    for x in (g["w_base"] * 0.42, -g["w_base"] * 0.08):
        p.append(mk.box("wiper", (x, y, z), (g["w_base"] * 0.62, 0.014, 0.012), mats, "trim_black",
                        0.0, rot=(slope, 0.0, 0.0)))
        p.append(mk.cylinder("wiper_pivot", (x + g["w_base"] * 0.28, y - 0.02, z - 0.004), 0.016,
                             0.02, mats, "trim_black", "Z", 8))
    return p
