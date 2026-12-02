"""Work trucks (look round 2): `bruiser` (lifted 1970s 4x4 pickup with a roll bar, light bar and
a bass-cannon subwoofer box in the bed) and `crusher` (armoured cab-over garbage truck with
front hydraulic compactor jaws over its `CompactorBay`). Original designs.
"""
import bpy

import _mesh_kit as mk
from _body import round_light
from _muscle import arch_flare

BRUISER = {
    "paint": (0.20, 0.30, 0.09), "colors": {"stripe": (0.88, 0.80, 0.58)},
    "tuck": 0.03, "crown": 0.01,
    "stations": [
        (-1.40, 0.70, 0.56, 0.95, 0.94),
        (-1.35, 0.745, 0.50, 1.00, 0.99),
        (-1.00, 0.755, 0.50, 1.02, 1.00),
        (-0.30, 0.755, 0.50, 1.03, 1.01),
        (0.40, 0.755, 0.50, 1.03, 1.02),
        (1.36, 0.755, 0.52, 1.03, 1.02),
        (1.41, 0.72, 0.57, 1.00, 0.99),
    ],
    "greenhouse": {
        "z_base": 1.02, "z_roof": 1.47, "w_base": 0.70, "w_roof": 0.64, "frame": 0.045,
        "y_base": (-0.34, 0.28, 0.36), "y_roof": (-0.10, 0.32), "deck_drop": 0.0,
    },
    "front_axle_y": -0.88, "rear_axle_y": 0.90,
    "wheel_x": 0.66, "wheel_z": 0.30, "wheel_radius": 0.30,
    "front_tyre_w": 0.36, "rear_tyre_w": 0.36, "tread": "offroad", "rim_style": "steel",
    "arch_radius": 0.43, "arch_inner_x": 0.38,
}


def bruiser_details(spec, mats):
    p = []
    # Nose: chrome grille shell, black mesh, rectangular lights, steel bumper and bull bar.
    p.append(mk.box("grille", (0.0, -1.40, 0.80), (1.24, 0.05, 0.30), mats, "chrome", 0.02))
    p.append(mk.box("grille_mesh", (0.0, -1.415, 0.80), (0.86, 0.03, 0.22), mats, "trim_black"))
    for k in range(3):
        p.append(mk.box("grille_bar", (0.0, -1.43, 0.73 + k * 0.07), (0.86, 0.02, 0.018), mats,
                        "chrome"))
    for sx in (1.0, -1.0):
        p.append(mk.box("headlight", (sx * 0.52, -1.425, 0.80), (0.16, 0.03, 0.12), mats,
                        "headlight", 0.01))
        p.append(mk.box("taillight", (sx * 0.70, 1.425, 0.86), (0.08, 0.03, 0.24), mats,
                        "taillight", 0.01))
        p.append(mk.box("mirror", (sx * 0.80, -0.30, 1.20), (0.05, 0.12, 0.18), mats, "chrome",
                        0.01))
        p.append(mk.tube("step", (sx * 0.80, -0.55, 0.50), (sx * 0.80, 0.30, 0.50), 0.035, mats,
                         "steel", 8))
        p.append(mk.box("side_stripe", (sx * 0.757, 0.0, 0.92), (0.01, 2.6, 0.05), mats, "stripe"))
        for y in (spec["front_axle_y"], spec["rear_axle_y"]):
            p.append(arch_flare(sx, y, spec, mats, "trim_black", 0.08))
            p.append(mk.tube("shock", (sx * 0.48, y + 0.12, 0.30), (sx * 0.58, y + 0.18, 0.66),
                             0.035, mats, "paint_yellow", 8))
    p.append(mk.box("bumper_f", (0.0, -1.47, 0.52), (1.56, 0.12, 0.16), mats, "steel", 0.02))
    for sx in (1.0, -1.0):
        p.append(mk.tube("bull_up", (sx * 0.36, -1.56, 0.45), (sx * 0.36, -1.50, 1.04), 0.04,
                         mats, "steel", 8))
    p.append(mk.tube("bull_top", (-0.40, -1.50, 1.04), (0.40, -1.50, 1.04), 0.04, mats, "steel", 8))
    p.append(mk.tube("bull_mid", (-0.40, -1.56, 0.70), (0.40, -1.56, 0.70), 0.035, mats, "steel", 8))
    p.append(mk.box("bumper_r", (0.0, 1.46, 0.55), (1.50, 0.10, 0.14), mats, "chrome", 0.02))
    # Rear truck details: bumper step pad, license plate, tow hitch + ball, D-rings, mudflaps.
    p.append(mk.box("bumper_pad", (0.0, 1.465, 0.625), (1.28, 0.08, 0.018), mats, "trim_black", 0.004))
    p.append(mk.box("plate_frame", (0.0, 1.512, 0.55), (0.30, 0.015, 0.15), mats, "trim_black", 0.004))
    p.append(mk.box("plate_face", (0.0, 1.520, 0.55), (0.26, 0.008, 0.115), mats, "stripe", 0.0))
    p.append(mk.box("hitch_bar", (0.0, 1.44, 0.43), (0.14, 0.24, 0.08), mats, "steel", 0.008))
    p.append(mk.cylinder("hitch_ball", (0.0, 1.55, 0.47), 0.032, 0.055, mats, "chrome", "Z", 12))
    for sx in (1.0, -1.0):
        p.append(mk.box("tow_shackle", (sx * 0.48, 1.52, 0.53), (0.05, 0.06, 0.08), mats, "steel", 0.008))
        p.append(mk.box("mudflap", (sx * 0.66, 1.32, 0.34), (0.32, 0.025, 0.34), mats, "rubber", 0.004))
        p.append(mk.box("tg_hinge", (sx * 0.68, 1.425, 1.07), (0.04, 0.03, 0.06), mats, "chrome", 0.004))
    # Bed: walls, tailgate with trim & handle, black liner.
    p.append(mk.box("bed_liner", (0.0, 0.90, 1.035), (1.38, 0.98, 0.01), mats, "trim_black"))
    for sx in (1.0, -1.0):
        p.append(mk.box("bed_wall", (sx * 0.72, 0.90, 1.165), (0.06, 1.02, 0.27), mats, "paint",
                        0.015))
    p.append(mk.box("tailgate", (0.0, 1.39, 1.165), (1.50, 0.06, 0.27), mats, "paint", 0.015))
    p.append(mk.box("tg_trim", (0.0, 1.424, 1.165), (1.34, 0.014, 0.095), mats, "trim_black", 0.004))
    p.append(mk.box("tg_stripe", (0.0, 1.432, 1.165), (1.28, 0.008, 0.035), mats, "stripe", 0.0))
    p.append(mk.box("tg_handle", (0.0, 1.428, 1.255), (0.18, 0.025, 0.045), mats, "chrome", 0.006))
    p.append(mk.box("bed_front", (0.0, 0.41, 1.165), (1.50, 0.06, 0.27), mats, "paint", 0.015))
    # Roll bar with four round off-road lights.
    for sx in (1.0, -1.0):
        p.append(mk.tube("roll_up", (sx * 0.64, 0.50, 1.03), (sx * 0.60, 0.48, 1.66), 0.045, mats,
                         "steel", 10))
        p.append(mk.tube("roll_stay", (sx * 0.60, 0.48, 1.66), (sx * 0.66, 1.25, 1.06), 0.035,
                         mats, "steel", 8))
    p.append(mk.tube("roll_top", (-0.62, 0.48, 1.66), (0.62, 0.48, 1.66), 0.045, mats, "steel", 10))
    for x in (-0.45, -0.15, 0.15, 0.45):
        p += round_light("spot", x, 0.40, 1.74, 0.065, mats)
    # Bass cannon: subwoofer box facing aft with two cones + dedicated `sub_glow` rings.
    glow_mat = bpy.data.materials.new("sub_glow")
    glow_mat.use_nodes = True
    bsdf = glow_mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.55, 0.56, 0.58, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.85
    bsdf.inputs["Roughness"].default_value = 0.25
    sub_mats = dict(mats)
    sub_mats["sub_glow"] = glow_mat
    p.append(mk.box("sub_box", (0.0, 1.0, 1.26), (1.04, 0.42, 0.44), mats, "trim_black", 0.03))
    for x in (-0.26, 0.26):
        p.append(mk.cylinder("sub_ring", (x, 1.215, 1.26), 0.18, 0.03, sub_mats, "sub_glow", "Y", 24))
        p.append(mk.cylinder("sub_cone", (x, 1.23, 1.26), 0.15, 0.02, mats, "rubber", "Y", 24))
        p.append(mk.cylinder("sub_cap", (x, 1.245, 1.26), 0.05, 0.02, sub_mats, "sub_glow", "Y", 16))
    return p


CRUSHER = {
    "paint": (0.10, 0.24, 0.14), "colors": {"stripe": (0.92, 0.66, 0.08)},
    "tuck": 0.03, "crown": 0.01,
    "stations": [
        (-1.44, 0.72, 0.44, 0.84, 0.83),
        (-1.40, 0.76, 0.42, 0.86, 0.85),
        (-0.60, 0.77, 0.42, 0.86, 0.85),
        (1.42, 0.77, 0.42, 0.86, 0.85),
        (1.46, 0.74, 0.46, 0.84, 0.83),
    ],
    "greenhouse": {
        "z_base": 0.85, "z_roof": 1.52, "w_base": 0.74, "w_roof": 0.71, "frame": 0.05,
        "y_base": (-1.32, -0.66, -0.62), "y_roof": (-1.22, -0.66), "deck_drop": 0.0,
    },
    "front_axle_y": -0.92, "rear_axle_y": 0.92,
    "wheel_x": 0.64, "wheel_z": 0.30, "wheel_radius": 0.30,
    "front_tyre_w": 0.30, "rear_tyre_w": 0.42, "rim_style": "steel", "tread": "chunky",
    "arch_radius": 0.40, "arch_inner_x": 0.40,
}


def crusher_details(spec, mats):
    p = []
    # Refuse body: ribbed box, top rails, rear tailgate with hazard chevrons.
    p.append(mk.box("container", (0.0, 0.42, 1.30), (1.56, 1.98, 0.90), mats, "paint", 0.05))
    for k in range(7):
        y = -0.48 + k * 0.30
        for sx in (1.0, -1.0):
            p.append(mk.box("rib", (sx * 0.785, y, 1.30), (0.035, 0.07, 0.84), mats, "paint",
                            0.01))
    for sx in (1.0, -1.0):
        p.append(mk.tube("rail", (sx * 0.70, -0.55, 1.80), (sx * 0.70, 1.38, 1.80), 0.03, mats,
                         "galv", 8))
        p.append(mk.box("band", (sx * 0.782, 0.42, 1.0), (0.01, 1.9, 0.08), mats, "stripe"))
    p.append(mk.box("tailgate", (0.0, 1.45, 1.20), (1.50, 0.12, 1.0), mats, "galv", 0.03))
    for k in range(5):
        p.append(mk.box("chevron", (-0.56 + k * 0.28, 1.515, 1.36), (0.12, 0.01, 0.30), mats,
                        "paint_yellow" if k % 2 == 0 else "trim_black", rot=(0.0, 0.5, 0.0)))
    for sx in (1.0, -1.0):
        p.append(mk.box("taillight", (sx * 0.62, 1.515, 0.62), (0.18, 0.02, 0.10), mats,
                        "taillight", 0.008))
        p.append(mk.tube("ram", (sx * 0.60, 1.40, 0.72), (sx * 0.66, 0.95, 1.65), 0.04, mats,
                         "chrome", 8))
    # Rear (the chase camera's view): hopper mouth with packer lip, step deck with grab rails,
    # striped bumper, stacked round lights, corner beacons, mud flaps.
    p.append(mk.box("hopper", (0.0, 1.52, 0.86), (1.00, 0.04, 0.30), mats, "trim_black", 0.01))
    p.append(mk.box("packer_lip", (0.0, 1.545, 1.04), (1.10, 0.07, 0.07), mats, "steel", 0.015))
    p.append(mk.box("hopper_sill", (0.0, 1.56, 0.69), (1.16, 0.12, 0.05), mats, "galv", 0.01))
    for k in range(4):
        p.append(mk.box("packer_rib", (-0.36 + k * 0.24, 1.53, 0.86), (0.04, 0.03, 0.26), mats,
                        "steel"))
    p.append(mk.box("step_deck", (0.0, 1.70, 0.42), (1.30, 0.30, 0.05), mats, "tread_plate", 0.01))
    for k in range(8):
        p.append(mk.box("bumper_band", (-0.70 + k * 0.20, 1.64, 0.29), (0.20, 0.10, 0.14), mats,
                        "paint_yellow" if k % 2 == 0 else "trim_black"))
    for sx in (1.0, -1.0):
        p.append(mk.tube("grab_rail", (sx * 0.74, 1.57, 0.47), (sx * 0.74, 1.57, 1.55), 0.025,
                         mats, "chrome", 8))
        p.append(mk.tube("rail_foot", (sx * 0.74, 1.57, 0.47), (sx * 0.74, 1.70, 0.45), 0.02,
                         mats, "chrome", 6))
        p += round_light("tail_round", sx * 0.62, 1.52, 0.86, 0.06, mats, "taillight", front=False)
        p += round_light("amber_round", sx * 0.62, 1.52, 1.02, 0.05, mats, "amber", front=False)
        # Riot steel mesh guard over the stacked rear lights (lower bar + round brake + amber).
        rx, ry = sx * 0.62, 1.555
        for rz in (0.56, 1.08):
            p.append(mk.box("rl_guard_h", (rx, ry, rz), (0.20, 0.012, 0.012), mats, "steel"))
        for ox in (-0.095, 0.095):
            p.append(mk.box("rl_guard_v", (rx + ox, ry, 0.82), (0.012, 0.012, 0.53), mats, "steel"))
        for k in range(1, 8):
            p.append(mk.box("rl_mesh_h", (rx, ry, 0.56 + k * (0.52 / 8.0)), (0.19, 0.006, 0.005),
                            mats, "trim_black"))
        for ox in (-0.048, 0.0, 0.048):
            p.append(mk.box("rl_mesh_v", (rx + ox, ry, 0.82), (0.005, 0.006, 0.51), mats,
                            "trim_black"))
        p.append(mk.box("rear_beacon", (sx * 0.64, 1.38, 1.81), (0.14, 0.14, 0.10), mats, "amber",
                        0.02))
        p.append(mk.box("mud_flap", (sx * 0.64, 1.27, 0.25), (0.30, 0.02, 0.30), mats, "rubber"))
    p.append(mk.tube("grab_bar", (-0.60, 1.58, 1.62), (0.60, 1.58, 1.62), 0.022, mats, "chrome", 8))
    # Cab-over front: black grille, round lights with riot cages, windshield riot mesh, beacon, stack.
    p.append(mk.box("grille", (0.0, -1.43, 0.66), (1.10, 0.04, 0.26), mats, "trim_black", 0.02))
    for sx in (1.0, -1.0):
        p += round_light("headlight", sx * 0.56, -1.44, 0.66, 0.07, mats)
        # Finer riot-truck steel mesh guard over each front headlight.
        hx, hy, hz = sx * 0.56, -1.485, 0.66
        for oz in (-0.074, 0.074):
            p.append(mk.box("hl_guard_f", (hx, hy, hz + oz), (0.16, 0.014, 0.011), mats, "steel"))
        for ox in (-0.074, 0.074):
            p.append(mk.box("hl_guard_s", (hx + ox, hy, hz), (0.011, 0.014, 0.158), mats, "steel"))
        for o in (-0.040, 0.0, 0.040):
            p.append(mk.box("hl_mesh_h", (hx, hy, hz + o), (0.15, 0.006, 0.005), mats, "trim_black"))
            p.append(mk.box("hl_mesh_v", (hx + o, hy, hz), (0.005, 0.006, 0.15), mats, "trim_black"))
        p.append(mk.box("mirror", (sx * 0.85, -1.15, 1.29), (0.04, 0.10, 0.30), mats, "chrome",
                        0.01))
        for mz in (1.40, 1.18):
            p.append(mk.tube("mirror_arm", (sx * 0.68, -1.18, mz), (sx * 0.85, -1.15, mz), 0.016,
                             mats, "chrome", 6))
        # Fine riot-police steel mesh guard over both side cab windows (7 horizontal x 7 vertical).
        for k in range(7):
            t = 0.06 + k * (0.88 / 6.0)
            wx = sx * (0.754 - 0.030 * t)
            wz = 0.86 + 0.64 * t
            y0 = -1.29 + 0.09 * t
            edge = k in (0, 6)
            p.append(mk.box("sw_bar_h", (wx, (y0 - 0.68) * 0.5, wz),
                            (0.010, abs(-0.68 - y0), 0.014 if edge else 0.006),
                            mats, "steel" if edge else "trim_black"))
        for i in range(7):
            wy = -1.21 + i * (0.53 / 6.0)
            edge = i in (0, 6)
            p.append(mk.box("sw_bar_v", (sx * 0.739, wy, 1.18),
                            (0.010, 0.014 if edge else 0.006, 0.58),
                            mats, "steel" if edge else "trim_black", rot=(0.0, sx * -0.045, 0.0)))
    # Fine riot-police steel mesh guard over the front windshield (9 horizontal x 15 vertical).
    for k in range(9):
        t = 0.05 + k * (0.88 / 8.0)
        wy = -1.330 + 0.10 * t
        wz = 0.86 + 0.64 * t
        edge = k in (0, 8)
        p.append(mk.box("ws_bar_h", (0.0, wy, wz), (1.36, 0.010, 0.016 if edge else 0.006),
                        mats, "steel" if edge else "trim_black"))
    for i in range(15):
        wx = -0.66 + i * (1.32 / 14.0)
        edge = i in (0, 14)
        p.append(mk.box("ws_bar_v", (wx, -1.281, 1.175), (0.016 if edge else 0.006, 0.010, 0.59),
                        mats, "steel" if edge else "trim_black", rot=(-0.15, 0.0, 0.0)))
    p.append(mk.box("beacon", (0.0, -0.95, 1.57), (0.30, 0.14, 0.10), mats, "amber", 0.02))
    p.append(mk.tube("stack", (0.74, -0.58, 0.85), (0.74, -0.58, 1.85), 0.05, mats, "chrome", 12))
    # Low-slung front ram bumper, forks & hydraulics bolted below the headlights (clear of windshield).
    for sx in (1.0, -1.0):
        p.append(mk.tube("arm", (sx * 0.68, -1.36, 0.54), (sx * 0.68, -1.64, 0.46), 0.06, mats,
                         "steel", 10))
        p.append(mk.box("fork", (sx * 0.54, -1.80, 0.42), (0.10, 0.36, 0.075), mats, "steel", 0.02))
        p.append(mk.tube("hydraulic", (sx * 0.58, -1.36, 0.48), (sx * 0.58, -1.64, 0.46), 0.032,
                         mats, "chrome", 8))
    p.append(mk.box("jaw_bar", (0.0, -1.64, 0.46), (1.46, 0.12, 0.11), mats, "steel", 0.02))
    p.append(mk.box("plow", (0.0, -1.52, 0.30), (1.52, 0.10, 0.24), mats, "paint_yellow", 0.02,
                    rot=(-0.35, 0.0, 0.0)))
    for sx in (1.0, -1.0):
        for y in (spec["front_axle_y"], spec["rear_axle_y"]):
            p.append(arch_flare(sx, y, spec, mats, "trim_black", 0.06))
    return p


TRUCKS = {"bruiser": (BRUISER, bruiser_details), "crusher": (CRUSHER, crusher_details)}
