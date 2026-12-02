"""Combat buggy (look round 2): `viper` — 1970s dune buggy on a tube cage, exposed rear engine
with chrome megaphone pipes, coil-overs on show and a vertical micro-missile pod on the roof
(Swarm Storm). No greenhouse, no wheel wells (wheels sit outboard). Original design.
"""
import bpy

import _mesh_kit as mk
from _body import round_light

VIPER = {
    "paint": (0.88, 0.58, 0.04), "colors": {"stripe": (0.05, 0.05, 0.06)},
    "tuck": 0.04, "crown": 0.02,
    "stations": [
        (-1.32, 0.30, 0.40, 0.52, 0.50),
        (-1.10, 0.42, 0.34, 0.56, 0.54),
        (-0.60, 0.50, 0.30, 0.58, 0.55),
        (0.30, 0.52, 0.28, 0.58, 0.55),
        (0.90, 0.50, 0.30, 0.60, 0.57),
        (1.18, 0.44, 0.34, 0.60, 0.58),
    ],
    "front_axle_y": -0.92, "rear_axle_y": 0.86,
    "wheel_x": 0.72, "wheel_z": 0.30, "wheel_radius": 0.30,
    "front_tyre_w": 0.24, "rear_tyre_w": 0.40, "tread": "offroad",
}

CAGE = "trim_black"


def viper_details(spec, mats):
    p = []
    t = lambda a, b, r=0.035, m=CAGE: p.append(mk.tube("cage", a, b, r, mats, m, 8))  # noqa: E731
    # Cockpit.
    p.append(mk.box("seat", (0.0, 0.10, 0.64), (0.44, 0.42, 0.10), mats, "trim_black", 0.03))
    p.append(mk.box("seat_back", (0.0, 0.30, 0.86), (0.44, 0.08, 0.46), mats, "trim_black", 0.03,
                    rot=(-0.2, 0.0, 0.0)))
    p.append(mk.tube("column", (0.0, -0.55, 0.62), (0.0, -0.32, 0.88), 0.02, mats, "chrome", 6))
    p.append(mk.cylinder("wheel", (0.0, -0.30, 0.90), 0.13, 0.025, mats, "trim_black", "Y", 18))
    # Roll cage: main hoop, front hoop, A-pillars, roof rails, rear stays, roof X-brace.
    for sx in (1.0, -1.0):
        t((sx * 0.48, 0.42, 0.56), (sx * 0.42, 0.42, 1.24), 0.04)
        t((sx * 0.30, -1.02, 0.54), (sx * 0.40, -0.22, 1.20))
        t((sx * 0.40, -0.22, 1.20), (sx * 0.42, 0.42, 1.24))
        t((sx * 0.42, 0.42, 1.24), (sx * 0.40, 1.12, 0.62))
        t((sx * 0.48, -0.40, 0.56), (sx * 0.40, -0.22, 1.20), 0.03)
    t((-0.42, 0.42, 1.24), (0.42, 0.42, 1.24), 0.04)
    t((-0.40, -0.22, 1.20), (0.40, -0.22, 1.20))
    t((-0.40, -0.22, 1.20), (0.42, 0.42, 1.24), 0.025)
    t((0.40, -0.22, 1.20), (-0.42, 0.42, 1.24), 0.025)
    t((-0.32, -1.40, 0.42), (0.32, -1.40, 0.42), 0.04, "steel")          # nose bumper
    for sx in (1.0, -1.0):
        t((sx * 0.30, -1.40, 0.42), (sx * 0.30, -1.20, 0.46), 0.035, "steel")
    p += round_light("spot", -0.22, -0.26, 1.29, 0.06, mats)
    p += round_light("spot", 0.22, -0.26, 1.29, 0.06, mats)
    # Rear engine with chrome valve covers, air filter and megaphone pipes.
    p.append(mk.box("engine", (0.0, 0.92, 0.72), (0.52, 0.44, 0.30), mats, "rim_dark", 0.04))
    for sx in (1.0, -1.0):
        p.append(mk.box("valve_cover", (sx * 0.17, 0.92, 0.90), (0.14, 0.40, 0.07), mats,
                        "chrome", 0.02))
        p.append(mk.tube("pipe", (sx * 0.24, 1.05, 0.70), (sx * 0.34, 1.42, 0.92), 0.04, mats,
                         "chrome", 10))
        p.append(mk.cylinder("megaphone", (sx * 0.35, 1.45, 0.94), 0.07, 0.10, mats, "chrome", "Y",
                             12))
        p.append(mk.box("taillight", (sx * 0.30, 1.22, 0.52), (0.10, 0.02, 0.06), mats,
                        "taillight", 0.008))
    p.append(mk.cylinder("air_filter", (0.0, 0.92, 0.97), 0.13, 0.09, mats, "chrome", "Z", 18,
                         0.01))
    # Front suspension A-arms and yellow coil-overs on all corners.
    for sx in (1.0, -1.0):
        for y, top in ((spec["front_axle_y"], 0.62), (spec["rear_axle_y"], 0.68)):
            t((sx * 0.40, y - 0.12, 0.40), (sx * 0.60, y, 0.32), 0.025, "chrome")
            t((sx * 0.40, y + 0.12, 0.40), (sx * 0.60, y, 0.32), 0.025, "chrome")
            p.append(mk.tube("coilover", (sx * 0.58, y, 0.36), (sx * 0.40, y + 0.05, top), 0.045,
                             mats, "paint_yellow", 10))
    # Swarm-storm micro-missile pod on the roof: 8 launch ports around all 4 sides of the box.
    # Ports use dedicated `swarm_port` material (black empty holes by default; glowing red when charged).
    port_mat = bpy.data.materials.new("swarm_port")
    port_mat.use_nodes = True
    bsdf = port_mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.02, 0.02, 0.025, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.7
    pmats = dict(mats)
    pmats["swarm_port"] = port_mat
    p.append(mk.box("pod", (0.0, 0.10, 1.36), (0.66, 0.46, 0.18), mats, "rim_dark", 0.03))
    # Front (2) & rear (2) ports along Y; left (2) & right (2) ports along X.
    for x in (-0.17, 0.17):
        for y, sy in ((-0.132, -1.0), (0.332, 1.0)):
            p.append(mk.cylinder("port_rim", (x, y, 1.36), 0.058, 0.024, mats, "steel", "Y", 14))
            p.append(mk.cylinder("port_dot", (x, y + sy * 0.008, 1.36), 0.042, 0.018, pmats,
                                 "swarm_port", "Y", 12))
    for y in (-0.01, 0.21):
        for x, sx in ((-0.332, -1.0), (0.332, 1.0)):
            p.append(mk.cylinder("port_rim", (x, y, 1.36), 0.058, 0.024, mats, "steel", "X", 14))
            p.append(mk.cylinder("port_dot", (x + sx * 0.008, y, 1.36), 0.042, 0.018, pmats,
                                 "swarm_port", "X", 12))
    # Nose stripe.
    p.append(mk.box("stripe", (0.0, -0.80, 0.565), (0.22, 0.90, 0.006), mats, "stripe"))
    return p


BUGGIES = {"viper": (VIPER, viper_details)}
