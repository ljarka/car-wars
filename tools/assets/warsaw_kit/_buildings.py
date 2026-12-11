"""Warsaw Bemowo buildings (T-033): a 1970s prefab block, a modern white-frame tower and the
underground car park under its plaza. Original stylized designs, CC0.
Blender Z-up, base at z = 0, centred on the origin; +Y = Godot -Z (north).
"""
import _mesh_kit as mk
from _dims import (FLOOR_H, GATE_W, GROUND_H, PILLAR_R, PILLAR_ROW, PILLAR_X, POD_CLEAR,
                   POD_L, POD_W, TRENCH_L, TALL_FLOORS, TALL_H,
                   TALL_L, TALL_W, TOWER_FLOORS, TOWER_H, TOWER_L, TOWER_W)


def block_tall(rng, mats):
    """Cream panel block, 10 storeys: window grid, stacked blue balconies, panel joints."""
    hw, hl = TALL_W / 2, TALL_L / 2
    p = [mk.box("core", (0, 0, TALL_H / 2), (TALL_W, TALL_L, TALL_H), mats, "panel_cream")]
    cols = [-15.0 + 3.0 * i for i in range(11)]
    balcony_cols = {1.0: (1, 4, 7, 10), -1.0: (2, 5, 8)}
    for f in range(TALL_FLOORS):
        z = f * FLOOR_H
        p.append(mk.box("joint", (0, 0, z + FLOOR_H), (TALL_W + 0.06, TALL_L + 0.06, 0.07), mats,
                        "panel_joint"))
        for sx in (1.0, -1.0):
            x = sx * (hw + 0.03)
            for i, y in enumerate(cols):
                if f == 0 and sx > 0 and i == 5:
                    continue                                        # entrance below
                bal = i in balcony_cols[sx] and f > 0
                h = 2.1 if bal else 1.4
                p.append(mk.box("window", (x, y, z + (1.05 if bal else 1.25) + 0.2), (0.06, 1.3, h),
                                mats, "window_dark"))
                if bal:
                    bx = sx * (hw + 0.6)
                    p.append(mk.box("bal_slab", (bx, y, z + 0.1), (1.2, 2.8, 0.16), mats,
                                    "panel_cream"))
                    p.append(mk.box("bal_front", (sx * (hw + 1.17), y, z + 0.65), (0.08, 2.8, 1.0),
                                    mats, "balcony_blue"))
        for sy in (1.0, -1.0):                                       # gable windows
            for x in (-3.0, 3.0):
                p.append(mk.box("gable_win", (x, sy * (hl + 0.03), z + 1.45), (1.2, 0.06, 1.3), mats,
                                "window_dark"))
    p.append(mk.box("entrance", (hw + 1.2, 0, 1.4), (2.4, 4.0, 0.25), mats, "panel_joint"))
    p.append(mk.box("door", (hw + 0.04, 0, 1.15), (0.06, 2.2, 2.3), mats, "window_dark"))
    for sx, sy in ((1, 1), (-1, -1)):
        p.append(mk.box("lift_room", (sx * 2.0, sy * 8.0, TALL_H + 1.2), (4.0, 5.0, 2.4), mats,
                        "panel_cream"))
    p.append(mk.tube("antenna", (1.5, -10.0, TALL_H), (1.5, -10.0, TALL_H + 3.5), 0.05, mats,
                     "steel", 6))
    return p


def block_modern(rng, mats):
    """White floor slabs + fins over dark recesses, glass balustrades (tower only; it stands on
    the podium in the layout)."""
    hw, hl = TOWER_W / 2, TOWER_L / 2
    p = [mk.box("core", (0, 0, TOWER_H / 2), (TOWER_W - 1.4, TOWER_L - 1.4, TOWER_H), mats,
                "recess_dark")]
    fins_x = [-hw + 0.25 + i * (TOWER_W - 0.5) / 8 for i in range(9)]
    for f in range(TOWER_FLOORS + 1):
        z = f * FLOOR_H
        p.append(mk.box("slab", (0, 0, z + 0.2), (TOWER_W, TOWER_L, 0.4 if f else 0.5), mats,
                        "facade_white"))
        if f == TOWER_FLOORS:
            break
        for sy in (1.0, -1.0):
            y = sy * (hl - 0.35)
            for i in range(8):
                x = (fins_x[i] + fins_x[i + 1]) / 2
                p.append(mk.box("window", (x, sy * (hl - 0.72), z + 1.5), (2.6, 0.05, 2.3), mats,
                                "window_dark"))
                if (i + f) % 3:
                    p.append(mk.box("rail", (x, y, z + 0.95), (3.1, 0.05, 1.0), mats,
                                    "glass_rail"))
        for sx in (1.0, -1.0):
            for y in (-2.5, 2.5):
                p.append(mk.box("side_win", (sx * (hw - 0.72), y, z + 1.5), (0.05, 2.0, 2.0), mats,
                                "window_dark"))
    for sy in (1.0, -1.0):
        for x in fins_x:
            # Fins stand 6 cm proud of the slab edges: coplanar faces z-fought (T-046 follow-up:
            # flickering dark squares where the baked AO of the slab met the fin).
            p.append(mk.box("fin", (x, sy * (hl - 0.22), TOWER_H / 2), (0.5, 0.56, TOWER_H), mats,
                            "facade_white"))
    for sx in (1.0, -1.0):
        for y in (-hl + 0.25, 0.0, hl - 0.25):
            p.append(mk.box("side_fin", (sx * (hw - 0.22), y, TOWER_H / 2), (0.56, 0.5, TOWER_H),
                            mats, "facade_white"))
    p.append(mk.box("roof_box", (6.0, 0, TOWER_H + 1.3), (6.0, 4.0, 2.6), mats, "facade_white"))
    return p


def parking_podium(rng, mats):
    """Underground car park (floor at z = 0, the arena's real ground) under the tower's plaza at
    street level (GROUND_H): inner walls with east / west gates, pillars, ceiling lamps, bay
    lines; the two ramp trenches' retaining walls; street-level rails, "P" signs and plaza lawns.
    The hole, the plaza slab and the ramps are layout terrain."""
    hw, hl = POD_W / 2, POD_L / 2
    p = [mk.box("floor", (0, 0, 0.02), (POD_W, POD_L, 0.04), mats, "garage_floor"),
         mk.box("ceiling", (0, 0, POD_CLEAR - 0.01), (POD_W, POD_L, 0.02), mats, "garage_wall")]
    for sy in (1.0, -1.0):                                         # north / south inner walls
        p.append(mk.box("inner_ns", (0, sy * (hl - 0.03), POD_CLEAR / 2), (POD_W, 0.04, POD_CLEAR),
                        mats, "garage_wall"))
    side = (POD_L - GATE_W) / 2
    for sx in (1.0, -1.0):
        for sy in (1.0, -1.0):                                     # east / west walls by the gates
            p.append(mk.box("inner_ew", (sx * (hw - 0.03), sy * (GATE_W / 2 + side / 2),
                                         POD_CLEAR / 2), (0.04, side, POD_CLEAR), mats,
                            "garage_wall"))
            p.append(mk.box("gate_post", (sx * (hw - 0.08), sy * (GATE_W / 2 + 0.15), POD_CLEAR / 2),
                            (0.12, 0.3, POD_CLEAR), mats, "paint_yellow"))
            # Trench retaining walls (concrete) and street-level rails along both edges.
            ty = sy * (GATE_W / 2 - 0.03)
            tx = sx * (hw + TRENCH_L / 2)
            p.append(mk.box("trench_wall", (tx, ty, GROUND_H / 2), (TRENCH_L, 0.06, GROUND_H), mats,
                            "concrete"))
            ry = sy * (GATE_W / 2 + 0.4)
            p.append(mk.tube("trench_rail", (sx * hw, ry, GROUND_H + 1.0),
                             (sx * (hw + TRENCH_L), ry, GROUND_H + 1.0), 0.05, mats, "galv", 8))
            for k in range(4):
                x = sx * (hw + k * TRENCH_L / 3)
                p.append(mk.box("rail_post", (x, ry, GROUND_H + 0.5), (0.08, 0.08, 1.0), mats,
                                "galv"))
        p.append(mk.box("gate_lintel", (sx * (hw - 0.08), 0, POD_CLEAR - 0.2), (0.12, GATE_W, 0.4),
                        mats, "paint_yellow"))
        for k in range(5):                                         # hazard chevrons on the lintel
            p.append(mk.box("chevron", (sx * (hw + 0.0), -GATE_W / 2 + 0.8 + k * 1.6, POD_CLEAR - 0.2),
                            (0.06, 0.5, 0.42), mats, "trim_black", rot=(0.6, 0.0, 0.0)))
        # "P" sign on a post at street level beside the top of the ramp.
        px, py = sx * (hw + TRENCH_L + 1.0), GATE_W / 2 + 1.4
        p.append(mk.cylinder("sign_post", (px, py, GROUND_H + 1.4), 0.06, 2.8, mats, "galv",
                             axis="Z", segments=8))
        p.append(mk.box("p_sign", (px, py, GROUND_H + 2.6), (0.1, 1.2, 1.2), mats, "sign_blue"))
        for c, sz in (((-0.25, 0.0), (0.04, 0.2, 0.9)), ((0.0, 0.28), (0.04, 0.5, 0.18)),
                      ((0.0, -0.02), (0.04, 0.5, 0.18)), ((0.22, 0.13), (0.04, 0.18, 0.48))):
            for d in (1.0, -1.0):
                p.append(mk.box("p_letter", (px + d * 0.06, py + c[0] * -d, GROUND_H + 2.6 + c[1]), sz,
                                mats, "trim_white"))
    for x in PILLAR_X:
        for sy in (1.0, -1.0):
            p.append(mk.cylinder("pillar", (x, sy * PILLAR_ROW, POD_CLEAR / 2), PILLAR_R, POD_CLEAR,
                                 mats, "garage_concrete", axis="Z", segments=12))
            p.append(mk.cylinder("pillar_band", (x, sy * PILLAR_ROW, 0.6), PILLAR_R + 0.02, 0.5,
                                 mats, "paint_yellow", axis="Z", segments=12))
        for y in (-PILLAR_ROW, 0.0, PILLAR_ROW):
            p.append(mk.box("ceiling_lamp", (x + 5.0, y, POD_CLEAR - 0.04), (2.4, 0.25, 0.06),
                            mats, "lamp"))
    for i in range(17):                                            # parking bay lines
        x = -hw + 2.0 + i * 2.5
        for sy in (1.0, -1.0):
            p.append(mk.box("bay_line", (x, sy * (hl - 2.6), 0.05), (0.1, 4.4, 0.02), mats,
                            "trim_white"))
    p.append(mk.box("lane_line", (0, 0, 0.05), (POD_W - 4.0, 0.15, 0.02), mats, "paint_yellow"))
    # Plaza at street level over the car park: paving border and lawn beds south of the tower.
    p.append(mk.box("plaza", (0, 0, GROUND_H + 0.02), (POD_W, POD_L, 0.04), mats, "paving"))
    for x in (-13.0, 13.0):
        p.append(mk.box("lawn", (x, -hl / 2, GROUND_H + 0.06), (12.0, hl - 2.5, 0.06), mats, "lawn"))
    return p


def garage_door(rng, mats):
    """Roll-up car park door for a gate (across X = the drive direction): a frame with a
    housing box above, and a `shutter` node of galvanised slats that the game lifts when a car
    comes near (`SceneryAnimator`). Closed shutter fills the gate; origin = gate floor centre."""
    hw = GATE_W / 2
    body = [mk.box("housing", (0, 0, POD_CLEAR - 0.25), (0.6, GATE_W + 0.4, 0.5), mats, "galv")]
    for sy in (1.0, -1.0):
        body.append(mk.box("guide", (0, sy * (hw + 0.05), (POD_CLEAR - 0.5) / 2), (0.25, 0.12,
                                                                                POD_CLEAR - 0.5),
                           mats, "galv"))
    shutter = [mk.box("panel", (0, 0, (POD_CLEAR - 0.5) / 2), (0.06, GATE_W, POD_CLEAR - 0.5), mats,
                      "shutter_grey")]
    n = 11
    for i in range(n):
        z = 0.15 + i * (POD_CLEAR - 0.8) / (n - 1)
        shutter.append(mk.box("slat", (0.04, 0, z), (0.03, GATE_W, 0.06), mats, "galv"))
    shutter.append(mk.box("bottom_bar", (0, 0, 0.06), (0.12, GATE_W, 0.12), mats, "paint_yellow"))
    return {"body": body, "moving": {"shutter": shutter}}
