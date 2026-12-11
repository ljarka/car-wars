"""1970s muscle cars (look round 2): `prototype` (orange fastback with louvers) and
`interceptor` (black-and-gold variant with a supercharger blower and a rear wing)."""
import math

import bmesh

import _mesh_kit as mk
from _body import chrome_bumper, round_light

MUSCLE = {
    "paint": (0.62, 0.13, 0.03),
    "tuck": 0.05, "crown": 0.025,
    # (y, half_width, z_bottom, z_belt, z_top_centre)
    "stations": [
        (-1.33, 0.64, 0.30, 0.58, 0.57),
        (-1.29, 0.70, 0.25, 0.64, 0.63),
        (-1.15, 0.735, 0.22, 0.68, 0.665),
        (-0.86, 0.745, 0.22, 0.70, 0.685),
        (-0.55, 0.745, 0.22, 0.71, 0.70),
        (-0.25, 0.735, 0.21, 0.715, 0.71),
        (0.10, 0.73, 0.21, 0.715, 0.71),
        (0.45, 0.755, 0.21, 0.725, 0.72),
        (0.82, 0.765, 0.22, 0.735, 0.725),
        (1.12, 0.755, 0.23, 0.735, 0.735),
        (1.28, 0.72, 0.26, 0.73, 0.75),
        (1.34, 0.66, 0.31, 0.70, 0.74),
    ],
    "greenhouse": {
        "z_base": 0.70, "z_roof": 1.04, "w_base": 0.67, "w_roof": 0.57, "frame": 0.04,
        "y_base": (-0.44, 0.52, 1.04), "y_roof": (-0.06, 0.38), "deck_drop": 0.0,
        "chrome_trim": True,
    },
    "front_axle_y": -0.84, "rear_axle_y": 0.84,
    "wheel_x": 0.60, "wheel_z": 0.30, "wheel_radius": 0.30,
    "front_tyre_w": 0.26, "rear_tyre_w": 0.32,
    "arch_radius": 0.37, "arch_inner_x": 0.42,
    "white_letters": True,
}


def muscle_details(spec, mats):
    p = []
    ys = spec.get("y_scale", 1.0)
    df = -(ys - 1.0) * 1.33  # front overhang shift (0 for Nova, -0.16 for Interceptor)
    dr = (ys - 1.0) * 1.34   # rear overhang shift (0 for Nova, +0.16 for Interceptor)
    # Nose: Interceptor gets twin sleek rectangular split headlights + chin splitter; Nova gets quad rounds.
    p.append(mk.box("grille", (0.0, -1.315 + df, 0.47), (1.12, 0.06, 0.17), mats, "trim_black", 0.02))
    if spec.get("blower"):
        p.append(mk.box("grille_split", (0.0, -1.345 + df, 0.47), (0.08, 0.03, 0.16), mats, "paint", 0.01))
        for sx in (1.0, -1.0):
            p.append(mk.box("hl_bezel", (sx * 0.40, -1.340 + df, 0.47), (0.28, 0.025, 0.105), mats,
                            "chrome", 0.008))
            p.append(mk.box("headlight", (sx * 0.40, -1.352 + df, 0.47), (0.24, 0.018, 0.075), mats,
                            "headlight", 0.004))
            p.append(mk.box("turn_sig", (sx * 0.40, -1.350 + df, 0.39), (0.16, 0.018, 0.028), mats,
                            "amber", 0.004))
        p.append(mk.box("chin_splitter", (0.0, -1.37 + df, 0.255), (1.28, 0.14, 0.03), mats,
                        "trim_black", 0.008))
    else:
        p.append(mk.box("grille_bar", (0.0, -1.345 + df, 0.47), (0.50, 0.02, 0.025), mats, "chrome", 0.008))
        for x in (0.30, 0.47):
            for sx in (1.0, -1.0):
                p += round_light("headlight", sx * x, -1.335 + df, 0.47, 0.058, mats)
    p += chrome_bumper("bumper_f", -1.38 + df, 0.33, 0.62, mats, front=True)
    # Hood: raised power bulge with a scoop.
    p.append(mk.box("bulge", (0.0, -0.80 + df * 0.5, 0.70), (0.46, 0.80 * ys, 0.06), mats, "paint", 0.03,
                    rot=(0.03, 0.0, 0.0)))
    if spec.get("blower"):
        p += blower(mats, df * 0.5)
    else:
        p.append(mk.box("scoop", (0.0, -0.78, 0.76), (0.30, 0.34, 0.09), mats, "paint", 0.03))
        p.append(mk.box("scoop_mouth", (0.0, -0.955, 0.765), (0.24, 0.02, 0.055), mats,
                        "trim_black", 0.01))
    if spec.get("wing"):
        p += rear_wing(mats, dr)
    # Rear: Interceptor gets quad round taillights in chrome bezels; Nova gets full-width bar.
    p.append(mk.box("tail_housing", (0.0, 1.335 + dr, 0.60), (1.18, 0.05, 0.13), mats, "trim_black",
                    0.015))
    if spec.get("blower"):
        for x in (0.28, 0.46):
            for sx in (1.0, -1.0):
                p += round_light("taillight", sx * x, 1.355 + dr, 0.60, 0.055, mats,
                                 lens="taillight", front=False)
    else:
        for sx in (1.0, -1.0):
            p.append(mk.box("taillight", (sx * 0.33, 1.36 + dr, 0.60), (0.46, 0.02, 0.09), mats,
                            "taillight", 0.008))
    p += chrome_bumper("bumper_r", 1.39 + dr, 0.36, 0.62, mats, front=False)
    p.append(mk.box("ducktail", (0.0, 1.30 + dr, 0.765), (1.30, 0.10, 0.035), mats, "paint", 0.015,
                    rot=(-0.35, 0.0, 0.0)))
    for sx in (1.0, -1.0):
        p.append(mk.cylinder("sidepipe", (sx * 0.785, -0.05, 0.25), 0.045, 1.0 * ys, mats, "chrome",
                             axis="Y", segments=12))
        p.append(mk.box("mirror", (sx * 0.74, -0.34, 0.78), (0.08, 0.05, 0.05), mats, "chrome",
                        0.015))
        p.append(mk.box("rocker", (sx * 0.735, 0.0, 0.27), (0.03, 1.05 * ys, 0.05), mats,
                        "trim_black", 0.01))
        # Door shut lines and handle, side marker lights.
        for y in (-0.42, 0.50):
            p.append(mk.box("door_seam", (sx * 0.737, y, 0.50), (0.012, 0.008, 0.40), mats,
                            "trim_black", 0.0))
        p.append(mk.box("handle", (sx * 0.742, 0.40, 0.64), (0.012, 0.09, 0.022), mats, "chrome",
                        0.005))
        p.append(mk.box("marker_f", (sx * 0.735, -1.20 + df, 0.52), (0.012, 0.08, 0.035), mats,
                        "amber", 0.004))
        p.append(mk.box("marker_r", (sx * 0.755, 1.22 + dr, 0.55), (0.012, 0.08, 0.035), mats,
                        "taillight", 0.004))
        for y in (spec["front_axle_y"], spec["rear_axle_y"]):
            p.append(arch_flare(sx, y, spec, mats))
    # Rear-window louvers on Nova only; Interceptor keeps a clean glass fastback rear window.
    if not spec.get("blower"):
        g = spec["greenhouse"]
        y0, z0 = g["y_roof"][1], g["z_roof"] - 0.01
        y1, z1 = g["y_base"][2], g["z_base"]
        slope = math.atan2(z1 - z0, y1 - y0)
        for i in range(7):
            t = 0.12 + 0.11 * i
            w = g["w_roof"] + (g["w_base"] * 0.94 - g["w_roof"]) * t
            y, z = y0 + (y1 - y0) * t, z0 + (z1 - z0) * t + 0.022
            p.append(mk.box("louver", (0.0, y, z), (2 * w - 0.12, 0.055, 0.012), mats, "trim_black",
                            0.0, rot=(slope + 0.35, 0.0, 0.0)))
    # Single wide racing stripe on the hood bulge and roof (sits on the surfaces).
    p.append(mk.box("stripe_bulge", (0.0, -0.80 + df * 0.5, 0.7325), (0.20, 0.79 * ys, 0.006), mats,
                    "stripe", 0.0, rot=(0.03, 0.0, 0.0)))
    p.append(mk.box("stripe_roof", (0.0, 0.18, 1.043), (0.20, 0.42, 0.006), mats, "stripe", 0.0))
    return p


def arch_flare(sx, y, spec, mats, mat="paint", width=0.05):
    """Half-ring lip around a wheel arch (slight fender flare)."""
    r_in, r_out, z = spec["arch_radius"] + 0.005, spec["arch_radius"] + width, spec["wheel_z"]
    x_in, x_out = spec["arch_inner_x"] + 0.30, spec["arch_inner_x"] + 0.345
    bm = bmesh.new()
    rings = []
    steps = 16
    for i in range(steps + 1):
        a = math.radians(8.0 + 164.0 * i / steps)
        c, s = math.cos(a), math.sin(a)
        prof = [(x_in, r_out), (x_out, r_out - 0.01), (x_out, r_in), (x_in, r_in)]
        rings.append([bm.verts.new((sx * px, y + pr * c, z + pr * s)) for px, pr in prof])
    for a, b in zip(rings, rings[1:]):
        for k in range(4):
            bm.faces.new((a[k], a[(k + 1) % 4], b[(k + 1) % 4], b[k]))
    bm.faces.new(rings[0])
    bm.faces.new(list(reversed(rings[-1])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return mk.new_object("flare", bm, [mat], mats)


def blower(mats, dy=0.0):
    """Supercharger through the hood: belt case, ribbed body, twin chrome intake stacks."""
    p = [mk.box("blower_base", (0.0, -0.80 + dy, 0.78), (0.34, 0.46, 0.10), mats, "chrome", 0.02),
         mk.box("blower", (0.0, -0.80 + dy, 0.88), (0.28, 0.40, 0.12), mats, "rim_dark", 0.025),
         mk.box("blower_belt", (0.0, -1.02 + dy, 0.83), (0.16, 0.05, 0.16), mats, "trim_black", 0.02)]
    for k in range(5):
        p.append(mk.box("blower_rib", (0.0, -0.96 + dy + k * 0.08, 0.945), (0.30, 0.015, 0.012), mats,
                        "chrome"))
    for y in (-0.88 + dy, -0.72 + dy):
        p.append(mk.cylinder("stack", (0.0, y, 1.0), 0.055, 0.14, mats, "chrome", "Z", 14))
        p.append(mk.cylinder("stack_mouth", (0.0, y, 1.071), 0.042, 0.01, mats, "trim_black", "Z",
                             14))
    return p


def rear_wing(mats, dy=0.0):
    p = [mk.box("wing", (0.0, 1.38 + dy, 0.90), (1.34, 0.17, 0.032), mats, "paint", 0.010,
                rot=(-0.10, 0.0, 0.0))]
    for sx in (1.0, -1.0):
        p.append(mk.box("wing_strut", (sx * 0.56, 1.35 + dy, 0.81), (0.038, 0.10, 0.17), mats,
                        "trim_black", 0.008))
        p.append(mk.box("wing_plate", (sx * 0.68, 1.38 + dy, 0.89), (0.02, 0.22, 0.10), mats, "stripe",
                        0.008))
    return p


INTERCEPTOR = dict(
    MUSCLE,
    paint=(0.02, 0.02, 0.025),
    colors={"stripe": (0.85, 0.62, 0.18)},
    y_scale=1.22,
    stations=[(y * 1.22, hw, zb, zbe, zt) for (y, hw, zb, zbe, zt) in MUSCLE["stations"]],
    greenhouse=dict(MUSCLE["greenhouse"], y_base=(-0.44, 0.62, 1.24), y_roof=(-0.04, 0.46)),
    front_axle_y=-1.03,
    rear_axle_y=1.03,
    blower=True,
    wing=True,
    rear_tyre_w=0.36,
)

MUSCLES = {"prototype": (MUSCLE, muscle_details), "interceptor": (INTERCEPTOR, muscle_details)}
