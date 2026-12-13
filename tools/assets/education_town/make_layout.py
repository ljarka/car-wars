"""Writes `game/arenas/education_town/layout.json` (T-055): a 300 x 300 m learning town
(`missions_only: true`, excluded from battle Arena Select) with the 6 owner-picked zones
(3 Number Islands, 4 Numbered Rooftops, 6 Number Skittles, 8 Answer Drawbridge, 10 Coin Street,
11 Paint Workshop). Plain Python 3 (no Blender):

    python3 tools/assets/education_town/make_layout.py
"""
import json
import math
import os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
OUT = os.path.join(ROOT, "game", "arenas", "education_town", "layout.json")
KIT = "res://assets/generated/warsaw_kit/"
FOLIAGE = "res://assets/generated/foliage/"
QTREES = "res://assets/quaternius_trees/"
SCARS = "res://assets/sketchfab_cars/"

HALF = 150.0  # 300 x 300 m playable town


def box(pos, size, material="concrete", yaw=0.0):
    d = {
        "type": "box",
        "pos": [round(v, 3) for v in pos],
        "size": [round(v, 3) for v in size],
        "material": material,
    }
    if yaw:
        d["yaw_deg"] = yaw
    return d


def seg(a, b, width, style="asphalt"):
    dx, dz = b[0] - a[0], b[1] - a[1]
    return {
        "pos": [round((a[0] + b[0]) / 2, 2), 0.0, round((a[1] + b[1]) / 2, 2)],
        "size": [width, round(math.hypot(dx, dz), 2)],
        "yaw_deg": round(math.degrees(math.atan2(dx, dz)), 2),
        "style": style,
    }


def terrain():
    t = []
    # 4 low perimeter walls (4 draw calls total instead of 32 wall prefabs).
    t.append(box((0, 1.6, -HALF), (HALF * 2 + 2, 3.2, 2.0), "concrete"))
    t.append(box((0, 1.6, HALF), (HALF * 2 + 2, 3.2, 2.0), "concrete"))
    t.append(box((-HALF, 1.6, 0), (2.0, 3.2, HALF * 2 + 2), "concrete"))
    t.append(box((HALF, 1.6, 0), (2.0, 3.2, HALF * 2 + 2), "concrete"))

    # Zone 3: Number Islands (NW lake centered at -78, -78) — 4 raised grass islands + 4 jump ramps.
    islands = [(-98, -98), (-58, -98), (-98, -58), (-58, -58)]
    for ix, iz in islands:
        t.append({
            "type": "cylinder",
            "pos": [ix, 0.0, iz],
            "size": [17.0, 1.5, 17.0],
            "material": "grass",
        })
    # Launch ramps pointing toward each island (low edge at pos, rises along local -Z).
    t.append({"type": "ramp", "pos": [-98, 0.0, -34], "size": [8.0, 2.2, 10.0], "yaw_deg": 0, "material": "ramp"})
    t.append({"type": "ramp", "pos": [-58, 0.0, -34], "size": [8.0, 2.2, 10.0], "yaw_deg": 0, "material": "ramp"})
    t.append({"type": "ramp", "pos": [-122, 0.0, -98], "size": [8.0, 2.2, 10.0], "yaw_deg": 270, "material": "ramp"})
    t.append({"type": "ramp", "pos": [-34, 0.0, -98], "size": [8.0, 2.2, 10.0], "yaw_deg": 90, "material": "ramp"})

    # Zone 4: Numbered Rooftops (NE district centered at 80, -80) — 4 towers of distinct heights.
    # Tower 4 matches CarLift.travel_height_m (32.3 m) so the car lift lands flush with the roof.
    towers = [
        (58, -102, 20.0, 10.0, 20.0, "concrete"),
        (102, -102, 20.0, 16.0, 20.0, "concrete"),
        (102, -58, 20.0, 22.0, 20.0, "concrete"),
        (58, -58, 22.0, 32.3, 22.0, "concrete"),
    ]
    for tx, tz, w, h, d, mat in towers:
        t.append(box((tx, h / 2.0, tz), (w, h, d), mat))

    # Zone 6: Number Skittles (SW district at x = -80, z = 44..118) — backstop & side curbs.
    t.append(box((-80, 2.0, 118), (28.0, 4.0, 2.0), "concrete"))
    t.append(box((-95, 0.7, 88), (1.4, 1.4, 58.0), "accent"))
    t.append(box((-65, 0.7, 88), (1.4, 1.4, 58.0), "accent"))

    # Zone 8: Answer Drawbridge / Gates (North Boulevard at z = -68) — 4 gate piers + overhead beam.
    for px in (-14.5, -5.0, 5.0, 14.5):
        t.append(box((px, 3.3, -68.0), (1.2, 6.6, 2.2), "concrete"))
    t.append(box((0.0, 7.1, -68.0), (31.0, 1.6, 2.4), "accent"))
    # Flanking bridge guard walls along the canal banks.
    t.append(box((-22.0, 1.0, -68.0), (14.0, 2.0, 1.4), "rock"))
    t.append(box((22.0, 1.0, -68.0), (14.0, 2.0, 1.4), "rock"))

    # Zone 11: Paint Workshop (South Town Square at x = 0, z = 92, open north toward z = 82).
    t.append(box((0.0, 3.2, 102.0), (20.0, 6.4, 1.2), "concrete"))       # back wall
    t.append(box((-9.4, 3.2, 92.0), (1.2, 6.4, 20.0), "concrete"))       # west wall
    t.append(box((9.4, 3.2, 92.0), (1.2, 6.4, 20.0), "concrete"))        # east wall
    t.append(box((0.0, 6.6, 92.0), (21.6, 0.8, 21.6), "accent"))         # bright roof
    t.append(box((0.0, 5.1, 82.4), (20.0, 2.6, 1.2), "concrete"))        # front lintel
    t.append(box((-6.7, 1.9, 82.4), (5.4, 3.8, 1.2), "concrete"))        # front west pier
    t.append(box((6.7, 1.9, 82.4), (5.4, 3.8, 1.2), "concrete"))         # front east pier
    return t


def prefabs():
    return [
        # Car lift on the south face of Tower 4 (58, -58, depth 22 -> south wall at z = -47).
        {"scene": "car_lift", "pos": [58.0, 0.0, -43.6], "yaw_deg": 0},
        # Roll-up garage door at the Paint Workshop entrance (spans X when yaw = 90).
        {"scene": "garage_door", "pos": [0.0, 0.0, 82.4], "yaw_deg": 90},
        # Roll-up garage door at the center lane of the Answer Drawbridge / Gate.
        {"scene": "garage_door", "pos": [0.0, 0.0, -68.0], "yaw_deg": 90},
    ]


def pads():
    spec = [
        ("boost", (-98.0, 0.0, -24.0)),      # approach to Number Islands (left)
        ("boost", (-58.0, 0.0, -24.0)),      # approach to Number Islands (right)
        ("boost", (-80.0, 0.0, 52.0)),       # approach to Number Skittles
        ("boost", (0.0, 0.0, -34.0)),        # approach to Answer Drawbridge
        ("boost", (36.0, 0.0, 80.0)),        # approach to Coin Street
        ("boost", (80.0, 0.0, -24.0)),       # approach to Numbered Rooftops
        ("drone", (58.0, 32.3, -58.0)),      # Drone Crate on Tower 4 roof (fly to other roofs)
        ("drone", (80.0, 0.0, -80.0)),       # Drone Crate in Rooftops plaza
    ]
    return [{"id": i, "kind": k, "pos": list(p)} for i, (k, p) in enumerate(spec)]


def props():
    # Street lamps along Central Square and Coin Street (knockable fun, <= 48 cap).
    lamps = [
        (-10, -20, 270), (10, -20, 90), (-10, 26, 270), (10, 26, 90),
        (-28, -8, 180), (28, -8, 180), (-28, 8, 0), (28, 8, 0),
        (54, 68, 180), (80, 68, 180), (106, 68, 180),
        (54, 92, 0), (80, 92, 0), (106, 92, 0),
    ]
    return [
        {"id": i, "kind": "lamp_post", "pos": [x, 0.0, z], "yaw_deg": yaw}
        for i, (x, z, yaw) in enumerate(lamps)
    ]


def roads():
    return [
        # Central Square + North-South & East-West Avenues.
        {"pos": [0.0, 0.0, 0.0], "size": [34.0, 34.0], "yaw_deg": 0.0, "style": "asphalt"},
        seg((0, -132), (0, 82), 12),
        seg((-132, 0), (132, 0), 12),
        # Outer Ring Boulevard connecting every district.
        seg((-132, -132), (132, -132), 10),
        seg((-132, 132), (132, 132), 10),
        seg((-132, -132), (-132, 132), 10),
        seg((132, -132), (132, 132), 10),
        # Zone 3 (Number Islands) southern shore approach.
        seg((-122, -24), (-34, -24), 10),
        seg((-80, -24), (-80, 0), 10),
        # Zone 4 (Numbered Rooftops) plaza + approach.
        {"pos": [80.0, 0.0, -80.0], "size": [26.0, 26.0], "yaw_deg": 0.0, "style": "asphalt"},
        seg((80, -68), (80, 0), 10),
        # Zone 6 (Number Skittles) bowling alley runway.
        seg((-80, 0), (-80, 114), 20),
        seg((-92, 62), (-92, 114), 1.4, "hazard"),
        seg((-68, 62), (-68, 114), 1.4, "hazard"),
        # Zone 8 (Answer Drawbridge) wide 3-lane bridge deck.
        {"pos": [0.0, 0.0, -68.0], "size": [28.0, 22.0], "yaw_deg": 0.0, "style": "asphalt"},
        # Zone 10 (Coin Street) wide shopping boulevard.
        seg((32, 80), (132, 80), 20),
        seg((80, 0), (80, 80), 10),
        # Zone 11 (Paint Workshop) forecourt + interior bay floor.
        {"pos": [0.0, 0.0, 70.0], "size": [26.0, 24.0], "yaw_deg": 0.0, "style": "asphalt"},
        {"pos": [0.0, 0.0, 92.0], "size": [18.0, 18.0], "yaw_deg": 0.0, "style": "hazard"},
    ]


def scenery():
    s = []
    # Distant backdrop buildings outside the 300 m perimeter (batched, no shadows -> cheap GPU).
    for i, (x, z, yaw) in enumerate([
        (-180, -100, 0), (-180, 0, 0), (-180, 100, 0),
        (180, -100, 0), (180, 0, 0), (180, 100, 0),
        (-100, -180, 90), (0, -180, 90), (100, -180, 90),
        (-100, 180, 90), (0, 180, 90), (100, 180, 90),
    ]):
        s.append({
            "scene": KIT + "block_tall.glb",
            "pos": [x, 0.0, z],
            "yaw_deg": yaw,
            "cast_shadow": False,
        })

    # Trees framing the avenues and parks (only 3 meshes -> 3 MultiMesh draw calls total!).
    tree_models = [QTREES + "oak_a.glb", QTREES + "birch_a.glb", QTREES + "pine_a.glb"]
    tree_pts = [
        # Central square corners
        (-22, -22), (22, -22), (-22, 22), (22, 22),
        # Around Lake (NW)
        (-128, -124), (-128, -60), (-128, -32), (-32, -124), (-78, -124),
        # Around Rooftops (NE)
        (36, -124), (124, -124), (124, -36), (36, -36),
        # Around Skittles (SW)
        (-112, 48), (-112, 80), (-112, 112), (-48, 48), (-48, 80), (-48, 112),
        # Along Coin Street (SE)
        (46, 62), (68, 62), (92, 62), (114, 62),
        (46, 98), (68, 98), (92, 98), (114, 98),
        # Around Paint Workshop (South)
        (-24, 78), (24, 78), (-24, 106), (24, 106),
    ]
    for i, (x, z) in enumerate(tree_pts):
        s.append({
            "scene": tree_models[i % len(tree_models)],
            "pos": [x, 0.0, z],
            "yaw_deg": (i * 53) % 360,
            "scale": 1.15,
            "cast_shadow": i < 12,  # shadow only on inner trees to keep mobile shadow pass fast
        })

    # Bushes & benches (each batched into 1 MultiMesh, no shadows).
    for i, (x, z) in enumerate([
        (-26, -16), (26, -16), (-26, 16), (26, 16),
        (-34, -46), (-34, -110), (34, -46), (34, -110),
        (-42, 64), (-42, 96), (38, 66), (38, 94),
        (-16, 62), (16, 62), (-16, 112), (16, 112),
    ]):
        s.append({
            "scene": FOLIAGE + "bush_green.glb",
            "pos": [x, 0.0, z],
            "yaw_deg": (i * 67) % 360,
            "cast_shadow": False,
        })

    for x, z, yaw in [
        (-18, -14, 0), (18, -14, 0), (-18, 14, 180), (18, 14, 180),
        (58, 66, 0), (96, 66, 0), (58, 94, 180), (96, 94, 180),
    ]:
        s.append({"scene": KIT + "bench.glb", "pos": [x, 0.0, z], "yaw_deg": yaw, "cast_shadow": False})

    # A few parked display cars near the Paint Workshop and Coin Street.
    cars = ["car_01", "car_02", "car_03", "car_04"]
    for i, (x, z, yaw) in enumerate([
        (-16, 86, 45), (16, 86, 315), (60, 108, 0), (100, 108, 180),
    ]):
        s.append({"scene": SCARS + cars[i % len(cars)] + ".glb", "pos": [x, 0.0, z], "yaw_deg": yaw})
    return s


def waypoints():
    n = {
        0: (0, 0, 0),
        1: (0, 0, -34),
        2: (0, 0, -68),
        3: (0, 0, -132),
        4: (0, 0, 44),
        5: (0, 0, 72),
        6: (-80, 0, 0),
        7: (-132, 0, 0),
        8: (80, 0, 0),
        9: (132, 0, 0),
        10: (-80, 0, -24),
        11: (-98, 0, -24),
        12: (-98, 1.5, -58),
        13: (-132, 0, -132),
        14: (80, 0, -80),
        15: (132, 0, -132),
        16: (-80, 0, 52),
        17: (-80, 0, 96),
        18: (-132, 0, 132),
        19: (80, 0, 80),
        20: (132, 0, 80),
        21: (132, 0, 132),
        22: (0, 0, 132),
    }
    nodes = [{"id": i, "pos": [x, y, z]} for i, (x, y, z) in sorted(n.items())]
    pairs = [
        (0, 1), (1, 2), (2, 3), (0, 4), (4, 5),
        (0, 6), (6, 7), (0, 8), (8, 9),
        (6, 10), (10, 11),
        (7, 13), (13, 3), (3, 15), (15, 9),
        (8, 14),
        (6, 16), (16, 17), (7, 18), (18, 22), (22, 21), (21, 20), (20, 9),
        (8, 19), (19, 20), (4, 19), (5, 22),
    ]
    edges = []
    for a, b in pairs:
        edges += [{"a": a, "b": b, "type": "drive"}, {"a": b, "b": a, "type": "drive"}]
    # Ramp & jump onto Island 3 + return drive off the island.
    edges.append({"a": 11, "b": 12, "type": "ramp", "oneway": True})
    edges.append({"a": 12, "b": 10, "type": "jump", "oneway": True})
    return {"nodes": nodes, "edges": edges}


def zones():
    """Structured metadata read by `EducationTownZones` (3D numbers, lake, skittles, coins, signs)."""
    return {
        "islands": {
            "lake_pos": [-78.0, 0.08, -78.0],
            "lake_size": [78.0, 78.0],
            "items": [
                {"pos": [-98.0, 1.5, -98.0], "label": "4"},
                {"pos": [-58.0, 1.5, -98.0], "label": "6"},
                {"pos": [-98.0, 1.5, -58.0], "label": "8"},
                {"pos": [-58.0, 1.5, -58.0], "label": "10"},
            ],
        },
        "rooftops": {
            "items": [
                {"pos": [58.0, 10.0, -102.0], "label": "4"},
                {"pos": [102.0, 16.0, -102.0], "label": "8"},
                {"pos": [102.0, 22.0, -58.0], "label": "12"},
                {"pos": [58.0, 32.3, -58.0], "label": "16"},
            ],
        },
        "skittles": {
            "arch_pos": [-80.0, 0.0, 62.0],
            "items": [
                {"pos": [-80.0, 0.0, 82.0], "label": "1"},
                {"pos": [-86.0, 0.0, 90.0], "label": "2"},
                {"pos": [-74.0, 0.0, 90.0], "label": "3"},
                {"pos": [-92.0, 0.0, 98.0], "label": "4"},
                {"pos": [-80.0, 0.0, 98.0], "label": "5"},
                {"pos": [-68.0, 0.0, 98.0], "label": "6"},
            ],
        },
        "drawbridge": {
            "canal_pos": [0.0, 0.005, -68.0],
            "canal_size": [58.0, 14.0],
            "board_pos": [0.0, 7.1, -66.7],
            "lanes": [
                {"pos": [-9.75, 5.2, -66.7], "label": "3"},
                {"pos": [0.0, 5.2, -66.7], "label": "5"},
                {"pos": [9.75, 5.2, -66.7], "label": "7"},
            ],
        },
        "coin_street": {
            "arch_pos": [44.0, 0.0, 80.0],
            "coins": [
                {"pos": [56.0, 1.55, 74.0], "value": 1},
                {"pos": [56.0, 1.55, 80.0], "value": 2},
                {"pos": [56.0, 1.55, 86.0], "value": 5},
                {"pos": [78.0, 1.55, 74.0], "value": 5},
                {"pos": [78.0, 1.55, 80.0], "value": 1},
                {"pos": [78.0, 1.55, 86.0], "value": 2},
                {"pos": [100.0, 1.55, 74.0], "value": 2},
                {"pos": [100.0, 1.55, 80.0], "value": 5},
                {"pos": [100.0, 1.55, 86.0], "value": 1},
            ],
        },
        "paint_workshop": {
            "sign_pos": [0.0, 5.2, 81.7],
            "price_pos": [-6.7, 2.3, 81.7],
            "bay_pos": [0.0, 0.05, 92.0],
        },
    }


def main():
    layout = {
        "id": "arena:education_town",
        "name_key": "ARENA_EDUCATION_TOWN",
        "missions_only": True,
        "size_m": [300, 300],
        "notes": "Education Town (T-055): 300 x 300 m learning arena (missions_only). "
                 "Zones (owner's pick): 3 Number Islands (NW lake), 4 Numbered Rooftops (NE towers "
                 "+ car lift + Drone Crate), 6 Number Skittles (SW bowling lane), 8 Answer Drawbridge "
                 "(North Boulevard), 10 Coin Street (SE boulevard), 11 Paint Workshop (South Square). "
                 "Generated by tools/assets/education_town/make_layout.py - edit that, not this file.",
        "ground": {"size_m": 1600, "material": "ground"},
        "spawns": [
            {"slot": 0, "pos": [0.0, 1.2, 10.0], "yaw_deg": 0},
            {"slot": 1, "pos": [0.0, 1.2, -10.0], "yaw_deg": 180},
        ],
        "pads": pads(),
        "props": props(),
        "terrain": terrain(),
        "prefabs": prefabs(),
        "scenery": scenery(),
        "waypoints": waypoints(),
        "roads": roads(),
        "zones": zones(),
    }
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w") as f:
        json.dump(layout, f, indent=2)
        f.write("\n")
    print("wrote", OUT)


if __name__ == "__main__":
    main()
