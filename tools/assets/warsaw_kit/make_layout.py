"""Writes `game/arenas/warsaw_bemowo/layout.json` (T-033) from `_dims.py`, so the colliders
always match the Blender pieces. Plain Python 3 (no Blender):

    python3 tools/assets/warsaw_kit/make_layout.py

Godot coordinates: x east, z south (north = -z), y up. 164 x 164 m, day. The arena ground plane
is y = 0 and is the underground car park floor; the street level is raised to GROUND_H by
terrain boxes with a hole for the car park and its two ramp trenches (east and west).
"""
import json
import math
import os

from _dims import (GATE_W, GROUND_H, PARAPET_H, PILLAR_R, PILLAR_ROW, PILLAR_X, POD_CLEAR, POD_L,
                   POD_SLAB, POD_W, RAIL_H, SCHOOL_L, SCHOOL_LANDING_X1, SCHOOL_RAMP_W,
                   SCHOOL_RAMP_X0, SCHOOL_RAMP_X1, SCHOOL_ROOF, SCHOOL_W, TOWER_H, TOWER_L,
                   TOWER_W, TRENCH_L)

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
OUT = os.path.join(ROOT, "game", "arenas", "warsaw_bemowo", "layout.json")
KIT = "res://assets/generated/warsaw_kit/"
FOLIAGE = "res://assets/generated/foliage/"
QTREES = "res://assets/quaternius_trees/"
JELMS = "res://assets/jagobo_elms/"
SCARS = "res://assets/sketchfab_cars/"
CARS = "res://assets/kenney_car-kit/"
H = GROUND_H                      # street level
PZ = -63.0                        # car park centre (z); the tower stands on its north half
HL = POD_L / 2
SZ = 63.0                         # school centre (z); park side faces north
SHL = SCHOOL_L / 2
RAMP_Z = SZ - SHL - SCHOOL_RAMP_W / 2     # school ramp lane centre (z)
TALL = [(-44.0, -33.0, 0), (-44.0, 33.0, 0), (44.0, -33.0, 0), (44.0, 33.0, 0)]
EXTENT = 300.0                    # raised street level reaches the skyline
# T-045 sledding hill west of the park's main path, across from the basketball court: elliptical
# base 24 x 22 m, crest 4 m high set 2.5 m west of centre, so the long gentle run faces the court
# (east) and the back is steeper. Same profile as `ArenaBuilder.hill_height`.
HILL_C = (-15.5, -39.0)
HILL_SIZE = (24.0, 4.0, 22.0)
HILL_CREST = (-2.5, 0.0)
HILL_SINK = 0.15


def hill_height(x, z):
    """Hill surface height above street level at world (x, z); 0 off the hill."""
    ax, az = HILL_SIZE[0] / 2, HILL_SIZE[2] / 2
    cx, cz = HILL_CREST
    dx, dz = x - HILL_C[0] - cx, z - HILL_C[1] - cz
    d = math.hypot(dx, dz)
    if d < 1e-4:
        return HILL_SIZE[1]
    ux, uz = dx / d, dz / d
    qa = ux * ux / (ax * ax) + uz * uz / (az * az)
    qb = 2 * (cx * ux / (ax * ax) + cz * uz / (az * az))
    qc = cx * cx / (ax * ax) + cz * cz / (az * az) - 1
    reach = (-qb + math.sqrt(max(0.0, qb * qb - 4 * qa * qc))) / (2 * qa)
    t = d / reach
    if t >= 1:
        return 0.0
    return max(0.0, (HILL_SIZE[1] + HILL_SINK) * (math.cos(math.pi * t) + 1) / 2 - HILL_SINK)


def on_hill(x, z, margin=1.0):
    ax, az = HILL_SIZE[0] / 2 + margin, HILL_SIZE[2] / 2 + margin
    return ((x - HILL_C[0]) / ax) ** 2 + ((z - HILL_C[1]) / az) ** 2 <= 1.0


def box(pos, size, material="concrete", hidden=True, yaw=0.0):
    d = {"type": "box", "pos": [round(v, 3) for v in pos], "size": [round(v, 3) for v in size],
         "material": material}
    if yaw:
        d["yaw_deg"] = yaw
    if hidden:
        d["hidden"] = True
    return d


def street_level():
    """Ground boxes from 0 to H over [-EXTENT, EXTENT]^2 minus the car park + trench hole."""
    hw = POD_W / 2
    xs = [-EXTENT, -hw - TRENCH_L, -hw, hw, hw + TRENCH_L, EXTENT]
    zs = [-EXTENT, PZ - HL, PZ - GATE_W / 2, PZ + GATE_W / 2, PZ + HL, EXTENT]
    out = []
    for i in range(5):
        for j in range(5):
            x0, x1, z0, z1 = xs[i], xs[i + 1], zs[j], zs[j + 1]
            in_park = i == 2 and 1 <= j <= 3
            in_trench = i in (1, 3) and j == 2
            if in_park or in_trench:
                continue
            out.append(box(((x0 + x1) / 2, H / 2, (z0 + z1) / 2), (x1 - x0, H, z1 - z0),
                           "ground", hidden=False))
    return out


def terrain():
    t = street_level()
    hw = POD_W / 2
    t.append(box((0, POD_CLEAR + POD_SLAB / 2, PZ), (POD_W, POD_SLAB, POD_L), hidden=False))  # plaza
    for x in PILLAR_X:
        for sz in (-1.0, 1.0):
            t.append({"type": "cylinder", "pos": [x, 0, PZ + sz * PILLAR_ROW],
                      "size": [PILLAR_R * 2, POD_CLEAR, PILLAR_R * 2], "material": "concrete",
                      "hidden": True})
    # Ramps down into the car park: low edge at the gate, rising outward to street level.
    t.append({"type": "ramp", "pos": [-hw, 0, PZ], "size": [GATE_W, H, TRENCH_L], "yaw_deg": 90,
              "material": "concrete"})
    t.append({"type": "ramp", "pos": [hw, 0, PZ], "size": [GATE_W, H, TRENCH_L], "yaw_deg": 270,
              "material": "concrete"})
    # Street-level rails along both trench edges (the meshes' `trench_rail`): a car beside the
    # trench is kept out instead of dropping in sideways.
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            t.append(box((sx * (hw + TRENCH_L / 2), H + RAIL_H / 2, PZ + sz * (GATE_W / 2 + 0.4)),
                         (TRENCH_L, RAIL_H, 0.2)))
    tower_z = PZ - HL + TOWER_L / 2
    tower_roof_h = TOWER_H + 0.4  # matches `block_modern` top slab (z = TOWER_H..TOWER_H + 0.4)
    t.append(box((0, H + tower_roof_h / 2, tower_z), (TOWER_W, tower_roof_h, TOWER_L)))
    # Rooftop stair / lift house (`block_modern` `roof_box`: Blender x 6, 6 x 4 x 2.6 m) is solid.
    t.append(box((6.0, H + TOWER_H + 1.3, tower_z), (6.0, 2.6, 4.0)))
    # School: body, roof parapets (gap where the landing meets the roof), roof stair house.
    t.append(box((0, H + SCHOOL_ROOF / 2, SZ), (SCHOOL_W, SCHOOL_ROOF, SCHOOL_L)))
    top = H + SCHOOL_ROOF + PARAPET_H / 2
    for sx in (-1.0, 1.0):
        t.append(box((sx * (SCHOOL_W / 2 - 0.15), top, SZ), (0.3, PARAPET_H, SCHOOL_L)))
    t.append(box((0, top, SZ + SHL - 0.15), (SCHOOL_W, PARAPET_H, 0.3)))
    seg = SCHOOL_RAMP_X1 + SCHOOL_W / 2
    t.append(box((-SCHOOL_W / 2 + seg / 2, top, SZ - SHL + 0.15), (seg, PARAPET_H, 0.3)))
    t.append(box((-19.5, H + SCHOOL_ROOF + 1.5, SZ), (5.0, 3.0, 6.0)))
    # School ramp (rising east along the park side), landing, guard rails (stepped on the ramp).
    run = SCHOOL_RAMP_X1 - SCHOOL_RAMP_X0
    t.append({"type": "ramp", "pos": [SCHOOL_RAMP_X0, H, RAMP_Z],
              "size": [SCHOOL_RAMP_W, SCHOOL_ROOF, run], "yaw_deg": 270, "material": "concrete"})
    lw = SCHOOL_LANDING_X1 - SCHOOL_RAMP_X1
    t.append(box(((SCHOOL_RAMP_X1 + SCHOOL_LANDING_X1) / 2, H + SCHOOL_ROOF / 2, RAMP_Z),
                 (lw, SCHOOL_ROOF, SCHOOL_RAMP_W), hidden=False))
    rail_z = RAMP_Z - SCHOOL_RAMP_W / 2 + 0.1
    steps = 9
    for k in range(steps):
        x0 = SCHOOL_RAMP_X0 + run * k / steps
        x1 = x0 + run / steps
        y_top = H + SCHOOL_ROOF * (x1 - SCHOOL_RAMP_X0) / run + RAIL_H
        y_bot = H + SCHOOL_ROOF * (x0 - SCHOOL_RAMP_X0) / run
        t.append(box(((x0 + x1) / 2, (y_top + y_bot) / 2, rail_z), (x1 - x0, y_top - y_bot, 0.2)))
    ly = H + SCHOOL_ROOF + RAIL_H / 2
    t.append(box(((SCHOOL_RAMP_X1 + SCHOOL_LANDING_X1) / 2, ly, rail_z), (lw, RAIL_H, 0.2)))
    t.append(box((SCHOOL_LANDING_X1 - 0.1, ly, RAMP_Z), (0.2, RAIL_H, SCHOOL_RAMP_W)))
    # Kicker on the park path: boost (0, 40) -> jump north toward the Golden Crate.
    t.append({"type": "ramp", "pos": [0, H, 30], "size": [7.0, 1.35, 7.0], "yaw_deg": 0,
              "material": "ramp"})
    t.append({"type": "hill", "pos": [HILL_C[0], H, HILL_C[1]], "size": list(HILL_SIZE),
              "crest": list(HILL_CREST), "material": "grass"})
    return t


def scenery():
    s = [{"scene": KIT + "parking_podium.glb", "pos": [0, 0, PZ]},
         {"scene": KIT + "block_modern.glb", "pos": [0, H, PZ - HL + TOWER_L / 2]},
         {"scene": KIT + "school.glb", "pos": [0, H, SZ]}]
    for x, z, yaw in TALL:
        s.append({"scene": KIT + "block_tall.glb", "pos": [x, H, z], "yaw_deg": yaw})
    for i, (x, z, yaw) in enumerate([(-104, -60, 0), (-104, 0, 0), (-104, 60, 0), (104, -60, 0),
                                     (104, 0, 0), (104, 60, 0), (-60, 104, 90), (60, 104, 90),
                                     (-60, -104, 90), (60, -104, 90)]):
        s.append({"scene": KIT + ("block_modern.glb" if i % 4 == 3 else "block_tall.glb"),
                  "pos": [x, H, z], "yaw_deg": yaw})
    s.append({"scene": KIT + "basketball_court.glb", "pos": [18, H, -22]})
    s.append({"scene": KIT + "basketball_hoop.glb", "pos": [18, H, -37], "yaw_deg": 180})
    s.append({"scene": KIT + "basketball_hoop.glb", "pos": [18, H, -7]})
    s.append({"scene": KIT + "swing_set.glb", "pos": [-22, H, 18], "yaw_deg": 90})
    s.append({"scene": KIT + "slide.glb", "pos": [-13, H, 25], "yaw_deg": 45})
    for x, z, yaw in [(-12, 14, 0), (-28, 26, 90), (10, -40, 0), (26, -40, 0), (-8, 46, 180),
                      (8, 46, 180), (-34, -6, 90), (34, 6, 270)]:
        s.append({"scene": KIT + "bench.glb", "pos": [x, H, z], "yaw_deg": yaw})
    trees = [(-30, -20), (-32, 12), (-30, 40), (30, 42), (32, 16), (-31, -34), (34, -54),
             (-34, -46), (-6, 22), (12, 26), (-22, 6), (-33, 48), (36, 50), (-27, -51), (20, -44)]
    def on_court(x, z):
        return 9.0 <= x <= 27.0 and -38.5 <= z <= -5.5

    tree_models = [
        JELMS + "elm_a.glb", QTREES + "birch_a.glb", QTREES + "pine_a.glb",
        JELMS + "elm_b.glb", QTREES + "pine_b.glb",
    ]
    for i, (x, z) in enumerate(trees):
        s.append({"scene": tree_models[i % len(tree_models)], "pos": [x, H, z],
                  "yaw_deg": (i * 47) % 360, "scale": 1.05})
        # One intentional grass/flower cluster tucked near each tree base
        ang = i * 2.1
        tx, tz = round(x + math.cos(ang) * 2.4, 1), round(z + math.sin(ang) * 2.4, 1)
        if not on_court(tx, tz) and not on_hill(tx, tz):
            piece = "wildflower_tuft.glb" if i % 2 == 0 else "grass_tuft.glb"
            s.append({"scene": FOLIAGE + piece, "pos": [tx, H, tz],
                      "yaw_deg": (i * 73) % 360, "scale": round(1.0 + (i % 3) * 0.15, 2)})
    for i, (x, z) in enumerate([(-10, -24), (14, 40), (-26, 40), (-26, 12), (24, 24)]):
        if not on_court(x, z) and not on_hill(x, z):
            s.append({"scene": FOLIAGE + "bush_green.glb", "pos": [x, H, z], "yaw_deg": i * 70})
    park_tufts = [(-18, 12), (-25, 22), (-8, 18), (10, 16), (14, 32), (-16, -16), (-24, -24), (-18, 36)]
    for i, (x, z) in enumerate(park_tufts):
        if on_court(x, z) or on_hill(x, z):
            continue
        piece = "wildflower_tuft.glb" if i % 2 == 0 else "grass_tuft.glb"
        s.append({"scene": FOLIAGE + piece, "pos": [x, H, z],
                  "yaw_deg": (i * 59) % 360, "scale": round(1.05 + (i % 2) * 0.18, 2)})
    # A few grass tufts around the hill's lower slopes (owner: the slopes stay clean, mown grass).
    rng_k = 0
    for ring, count in ((0.82, 7),):
        for j in range(count):
            a = 2 * math.pi * (j + 0.37 * ring * 7) / count
            x = HILL_C[0] + HILL_CREST[0] * (1 - ring) + math.cos(a) * ring * HILL_SIZE[0] / 2
            z = HILL_C[1] + HILL_CREST[1] * (1 - ring) + math.sin(a) * ring * HILL_SIZE[2] / 2
            piece = "wildflower_tuft.glb" if rng_k == 3 else "grass_tuft.glb"
            s.append({"scene": FOLIAGE + piece,
                      "pos": [round(x, 2), round(H + hill_height(x, z) - 0.05, 3), round(z, 2)],
                      "yaw_deg": (rng_k * 67) % 360, "scale": round(0.9 + (rng_k % 3) * 0.15, 2)})
            rng_k += 1
    models = ["car_01", "car_02", "car_03", "car_04", "car_05"]
    # Fewer, higher-quality parked cars in realistic small clusters along both streets
    parked_z = (-60, -48, -24, -18, 18, 30, 54, 60)
    k = 0
    for sx in (-1.0, 1.0):
        for z in parked_z:
            if (sx > 0 and abs(z - 44) < 5) or (sx < 0 and abs(z + 44) < 5):
                continue
            s.append({"scene": SCARS + models[k % len(models)] + ".glb", "pos": [sx * 74, H, z],
                      "yaw_deg": 90 if sx < 0 else 270})
            k += 1
    for i, x in enumerate((-17.5, -12.5, 12.5, 17.5)):            # cars parked underground
        s.append({"scene": SCARS + models[(i * 2) % len(models)] + ".glb",
                  "pos": [x, 0, PZ + (8.5 if i % 2 else -8.5)], "yaw_deg": 0 if i % 2 else 180})
    return s


def seg(a, b, width, style="asphalt"):
    dx, dz = b[0] - a[0], b[1] - a[1]
    return {"pos": [round((a[0] + b[0]) / 2, 2), H, round((a[1] + b[1]) / 2, 2)],
            "size": [width, round(math.hypot(dx, dz), 2)],
            "yaw_deg": round(math.degrees(math.atan2(dx, dz)), 2), "style": style}


def roads():
    top = POD_W / 2 + TRENCH_L
    return [seg((-62, -78), (-62, 78), 10), seg((62, -78), (62, 78), 10),      # streets
            seg((-74, -70), (-74, 70), 8), seg((74, -70), (74, 70), 8),        # parking rows
            seg((-57, 0), (57, 0), 10), seg((-57, PZ), (-top, PZ), 9), seg((top, PZ), (57, PZ), 9),
            seg((-57, 75), (57, 75), 8), seg((0, -52), (0, -6), 6),
            seg((0, 6), (0, 48), 4), seg((-24, -30), (-6, -6), 3.5),
            seg((24, -30), (6, -6), 3.5), seg((-24, 30), (-6, 6), 3.5),
            seg((24, 30), (6, 6), 3.5)]


def pads():
    # Golden Crate deep in the underground car park (lifted above the painted floor), a crate at
    # the park centre, the Drone Crate on the tower roof.
    spec = [("special", (0, 0.08, PZ)), ("crate", (-62, H, -44)), ("crate", (62, H, 44)),
            ("crate", (-8, H + SCHOOL_ROOF, SZ)), ("crate", (26, H, -46)), ("crate", (0, H, 0)),
            ("crate", (12, H, PZ + 5.5)), ("repair", (-62, H, 44)), ("repair", (62, H, -44)),
            ("boost", (-30, H, 0)), ("boost", (30, H, 0)), ("boost", (0, H, -26)),
            ("boost", (0, H, 40)),
            # T-053 Drone Crate on the tower roof, west of the roof house: ride the car lift up,
            # grab it and glide down off the roof.
            ("drone", (-8, H + TOWER_H + 0.4, PZ - HL + TOWER_L / 2))]
    return [{"id": i, "kind": k, "pos": list(p)} for i, (k, p) in enumerate(spec)]


def props():
    spots = [(-48, -56), (-49.5, -57.2), (-48.4, -58.6), (48, -70), (49.4, -69), (48.6, -71.4),
             (-34, 60), (-35.4, 61.2), (34, 64), (35.4, 62.8), (-36, -40), (36, 40),
             (-10, 78), (10, 78), (-50, 70), (50, -76)]
    out = [{"id": i, "kind": "fuel_barrel", "pos": [x, H, z]} for i, (x, z) in enumerate(spots)]
    # Street lamps (T-047): knocked over by a fast car (`KnockableLamp`), solid for slow ones.
    lamps = [(x, -6.5, 180) for x in (-50, -32, -14, 14, 32, 50)] + [(x, 6.5, 0) for x in (-41, -23, 23, 41)]
    for z in (-48, -16, 16, 48):
        lamps += [(-56.5, z, 270), (56.5, z, 90)]
    for x, z, yaw in lamps:
        out.append({"id": len(out), "kind": "lamp_post", "pos": [x, H, z], "yaw_deg": yaw})
    return out


def waypoints():
    top = POD_W / 2 + TRENCH_L + 4.0
    n = {0: (0, H, 0), 1: (-30, H, 0), 2: (30, H, 0), 3: (-62, H, -60), 4: (-62, H, -30),
         5: (-62, H, 0), 6: (-62, H, 30), 7: (-62, H, 60), 8: (62, H, -60), 9: (62, H, -30),
         10: (62, H, 0), 11: (62, H, 30), 12: (62, H, 60), 13: (-top, H, PZ), 14: (-12, 0, PZ),
         15: (12, 0, PZ), 16: (top, H, PZ), 17: (0, H, -30), 18: (0, H, PZ + 7.0),
         19: (-24, H, -30), 20: (24, H, -30), 21: (-24, H, 30), 22: (24, H, 30), 23: (0, H, 44),
         24: (-30, H, 62), 25: (30, H, 62), 26: (0, H, 75), 27: (-30, H, 75), 28: (30, H, 75),
         29: (0, H, 38), 30: (0, H, 14), 31: (SCHOOL_RAMP_X0 - 7.0, H, RAMP_Z),
         32: ((SCHOOL_RAMP_X1 + SCHOOL_LANDING_X1) / 2, H + SCHOOL_ROOF, RAMP_Z),
         33: (14.0, H + SCHOOL_ROOF, SZ)}
    nodes = [{"id": i, "pos": [x, y, z]} for i, (x, y, z) in sorted(n.items())]
    pairs = [(3, 4), (4, 5), (5, 6), (6, 7), (8, 9), (9, 10), (10, 11), (11, 12), (5, 1), (1, 0),
             (0, 2), (2, 10), (3, 13), (14, 15), (16, 8), (0, 17), (17, 18), (17, 19), (17, 20),
             (19, 1), (20, 2), (21, 1), (21, 24), (22, 2), (22, 25),
             (23, 29), (30, 0), (23, 21), (23, 22), (24, 27), (27, 26), (26, 28), (28, 25),
             (27, 7), (28, 12), (24, 31), (32, 33)]
    edges = []
    for a, b in pairs:
        edges += [{"a": a, "b": b, "type": "drive"}, {"a": b, "b": a, "type": "drive"}]
    for a, b in ((13, 14), (15, 16), (31, 32)):
        edges += [{"a": a, "b": b, "type": "ramp"}, {"a": b, "b": a, "type": "ramp"}]
    edges.append({"a": 29, "b": 30, "type": "jump", "oneway": True})
    return {"nodes": nodes, "edges": edges}


BELT_OFFSET = 2.5          # belt lane centre from the street centre line (street 10 m wide)


def walls():
    # Roll-up doors at both car park gates (solid; `GarageDoor` rolls them up for near cars).
    w = [{"scene": "garage_door", "pos": [-POD_W / 2 + 0.4, 0, PZ], "yaw_deg": 0},
         {"scene": "garage_door", "pos": [POD_W / 2 - 0.4, 0, PZ], "yaw_deg": 0},
         # Car elevator in front of the modern tower's south facade: lifts cars to the roof.
         {"scene": "car_lift", "pos": [0.0, H, PZ + 3.4], "yaw_deg": 0}]
    # Conveyor belts (T-035, owner): one lane of each side street, 40 m each, both running toward
    # the cross street at z = 0 (point-symmetric; prefab moves cars along its local -Z).
    for z in (-40, -20):
        w.append({"scene": "conveyor_belt", "pos": [-62 - BELT_OFFSET, H, z], "yaw_deg": 180})
    for z in (40, 20):
        w.append({"scene": "conveyor_belt", "pos": [62 + BELT_OFFSET, H, z], "yaw_deg": 0})
    for c in (-60, -20, 20, 60):
        w += [{"scene": "wall", "pos": [c, H, -82], "yaw_deg": 0}, {"scene": "wall", "pos": [c, H, 82], "yaw_deg": 0},
              {"scene": "wall", "pos": [-82, H, c], "yaw_deg": 90}, {"scene": "wall", "pos": [82, H, c], "yaw_deg": 90}]
    return w


def main():
    layout = {
        "id": "arena:warsaw_bemowo", "name_key": "ARENA_WARSAW_BEMOWO", "size_m": [164, 164],
        "notes": "Warsaw Bemowo housing estate by day (T-033, owner's aerial plan + photos): 10-storey "
                 "prefab blocks (cream panels, blue balconies) around a park with paths, a basketball "
                 "court, a playground and a kicker; parking rows by the side streets; a modern white "
                 "tower on a plaza over an underground car park (ramps down from the east and west; "
                 "street level raised to 4.4 m, the car park floor is the ground plane); a primary "
                 "school with a ramp up to its roof court. Generated by tools/assets/warsaw_kit/"
                 "make_layout.py - edit that, not this file.",
        "ground": {"size_m": 1600, "material": "ground"},
        "spawns": [{"slot": 0, "pos": [-62, H + 1.2, 0], "yaw_deg": 270},
                   {"slot": 1, "pos": [62, H + 1.2, 0], "yaw_deg": 90}],
        "pads": pads(), "props": props(), "terrain": terrain(), "prefabs": walls(),
        "scenery": scenery(), "waypoints": waypoints(), "roads": roads(),
    }
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w") as f:
        json.dump(layout, f, indent=2)
        f.write("\n")
    print("wrote", OUT)


main()
