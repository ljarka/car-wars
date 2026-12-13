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
KAY = "res://assets/kaykit_platformer/"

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
    # 4 low pastel-cream perimeter walls (4 draw calls total).
    t.append(box((0, 1.3, -HALF), (HALF * 2 + 2, 2.6, 1.6), "concrete"))
    t.append(box((0, 1.3, HALF), (HALF * 2 + 2, 2.6, 1.6), "concrete"))
    t.append(box((-HALF, 1.3, 0), (1.6, 2.6, HALF * 2 + 2), "concrete"))
    t.append(box((HALF, 1.3, 0), (1.6, 2.6, HALF * 2 + 2), "concrete"))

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

    # Zone 4: Numbered Rooftops (NE district centered at 80, -80) — 4 colourful funfair towers.
    # Tower 4 matches CarLift.travel_height_m (32.3 m) so the car lift lands flush with the roof.
    towers = [
        (58, -102, 20.0, 10.0, 20.0, "metal"),
        (102, -102, 20.0, 16.0, 20.0, "rock"),
        (102, -58, 20.0, 22.0, 20.0, "concrete"),
        (58, -58, 22.0, 32.3, 22.0, "accent"),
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
        ("boost", (0.0, 0.0, -16.0)),        # approach to Answer Drawbridge (clear of Mission 1 gate at z=-34)
        ("boost", (36.0, 0.0, 80.0)),        # approach to Coin Street
        ("boost", (80.0, 0.0, -24.0)),       # approach to Numbered Rooftops
        ("drone", (58.0, 32.3, -58.0)),      # Drone Crate on Tower 4 roof (fly to other roofs)
        ("drone", (80.0, 0.0, -80.0)),       # Drone Crate in Rooftops plaza
    ]
    return [{"id": i, "kind": k, "pos": list(p)} for i, (k, p) in enumerate(spec)]


def props():
    # Street lamps along Central Square and Coin Street + 10 shooting-range barrels (spaced >= 12 m
    # apart so shooting one barrel never chain-detonates its neighbours, weapons.barrel_radius_m = 8.5).
    lamps = [
        (-10, -20, 270), (10, -20, 90), (-10, 26, 270), (10, 26, 90),
        (-28, -8, 180), (28, -8, 180), (-28, 8, 0), (28, 8, 0),
        (54, 68, 180), (80, 68, 180), (106, 68, 180),
        (54, 92, 0), (80, 92, 0), (106, 92, 0),
    ]
    out = [
        {"id": i, "kind": "lamp_post", "pos": [x, 0.0, z], "yaw_deg": yaw}
        for i, (x, z, yaw) in enumerate(lamps)
    ]
    barrels = [
        (48, 22), (62, 22), (76, 22), (90, 22), (104, 22),
        (48, 36), (62, 36), (76, 36), (90, 36), (104, 36),
    ]
    for x, z in barrels:
        out.append({"id": len(out), "kind": "fuel_barrel", "pos": [x, 0.0, z]})
    return out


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
    # Lush tree park perimeter & avenues (zero grey Warsaw blocks! Batched into 3 MultiMesh draw calls).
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
        (46, 56), (68, 56), (92, 56), (114, 56),
        (46, 104), (68, 104), (92, 104), (114, 104),
        # Around Paint Workshop (South)
        (-24, 78), (24, 78), (-24, 106), (24, 106),
        # Outer park woodland ring (shadowless -> cheap GPU)
        (-168, -120), (-168, -40), (-168, 40), (-168, 120),
        (168, -120), (168, -40), (168, 40), (168, 120),
        (-120, -168), (-40, -168), (40, -168), (120, -168),
        (-120, 168), (-40, 168), (40, 168), (120, 168),
    ]
    for i, (x, z) in enumerate(tree_pts):
        outer = abs(x) > 140 or abs(z) > 140
        s.append({
            "scene": tree_models[i % len(tree_models)],
            "pos": [x, 0.0, z],
            "yaw_deg": (i * 53) % 360,
            "scale": 1.65 if outer else 1.2,
            "cast_shadow": i < 12,
        })

    # Wildflowers & bushes (each batched into 1 MultiMesh, no shadows).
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
    for i, (x, z) in enumerate([
        (-19, -25), (19, -25), (-19, 25), (19, 25),
        (-45, -18), (-110, -18), (45, -18), (110, -18),
        (-45, 18), (-110, 18), (45, 18), (110, 18),
        (-20, 56), (20, 56), (-20, 118), (20, 118),
        (52, 62), (76, 62), (104, 62), (52, 98), (76, 98), (104, 98),
    ]):
        s.append({
            "scene": FOLIAGE + "wildflower_tuft.glb",
            "pos": [x, 0.0, z],
            "yaw_deg": (i * 41) % 360,
            "scale": 1.4,
            "cast_shadow": False,
        })

    for x, z, yaw in [
        (-18, -14, 0), (18, -14, 0), (-18, 14, 180), (18, 14, 180),
        (58, 66, 0), (96, 66, 0), (58, 94, 180), (96, 94, 180),
    ]:
        s.append({"scene": KIT + "bench.glb", "pos": [x, 0.0, z], "yaw_deg": yaw, "cast_shadow": False})

    # KayKit Platformer Pack (CC0) — funfair arches, jump hoops, flags, stars, chests, cones, signs.
    # 4 colourful avenue arches framing Central Square.
    for model, pos, yaw in [
        ("arch_wide_yellow.gltf", [0, 0.0, -24], 0),
        ("arch_wide_red.gltf", [0, 0.0, 24], 0),
        ("arch_wide_blue.gltf", [-24, 0.0, 0], 90),
        ("arch_wide_green.gltf", [24, 0.0, 0], 90),
    ]:
        s.append({"scene": KAY + model, "pos": pos, "yaw_deg": yaw, "scale": 3.4, "cast_shadow": False})

    # 4 colourful stunt hoops right over the Number Islands jump ramps!
    for model, pos, yaw in [
        ("hoop_yellow.gltf", [-98, 2.0, -44], 0),
        ("hoop_blue.gltf", [-58, 2.0, -44], 0),
        ("hoop_red.gltf", [-112, 2.0, -98], 90),
        ("hoop_green.gltf", [-44, 2.0, -98], 90),
    ]:
        s.append({"scene": KAY + model, "pos": pos, "yaw_deg": yaw, "scale": 3.4, "cast_shadow": False})

    # Festive waving flags around islands, drawbridge, rooftops plaza & skittles lane.
    flag_models = ["flag_A_blue.gltf", "flag_B_red.gltf", "flag_C_green.gltf", "flag_A_yellow.gltf"]
    flag_pts = [
        (-16, 0.0, -64), (16, 0.0, -64), (-16, 0.0, -72), (16, 0.0, -72),
        (-96, 0.0, 62), (-64, 0.0, 62), (-96, 0.0, 114), (-64, 0.0, 114),
        (68, 0.0, -68), (92, 0.0, -68), (68, 0.0, -92), (92, 0.0, -92),
        (-14, 0.0, 78), (14, 0.0, 78),
    ]
    for i, (x, y, z) in enumerate(flag_pts):
        s.append({"scene": KAY + flag_models[i % len(flag_models)], "pos": [x, y, z],
                  "yaw_deg": (i * 45) % 360, "scale": 2.8, "cast_shadow": False})

    # Giant colourful stars & gems floating above the carnival tents & Paint Workshop corners.
    star_models = ["star_yellow.gltf", "star_blue.gltf", "star_green.gltf", "heart_red.gltf"]
    for i, (x, y, z) in enumerate([
        (-42, 11.5, 26), (42, 11.5, -24), (42, 11.5, 32), (-42, 11.5, -18),
        (-11, 8.2, 82), (11, 8.2, 82),
    ]):
        s.append({"scene": KAY + star_models[i % len(star_models)], "pos": [x, y, z],
                  "yaw_deg": i * 35, "scale": 2.6, "cast_shadow": False})

    # Treasure chests along Coin Street + colourful cones along Skittles & Workshop.
    for i, (x, z, yaw) in enumerate([
        (67, 65, 0), (89, 65, 0), (67, 95, 180), (89, 95, 180),
    ]):
        m = "chest_large_yellow.gltf" if i % 2 == 0 else "chest_red.gltf"
        s.append({"scene": KAY + m, "pos": [x, 0.0, z], "yaw_deg": yaw, "scale": 2.2, "cast_shadow": False})

    for i, (x, z) in enumerate([
        (-92, 54), (-68, 54), (-92, 46), (-68, 46),
        (-12, 66), (12, 66), (-12, 74), (12, 74),
    ]):
        m = "cone_red.gltf" if i % 2 == 0 else "cone_yellow.gltf"
        s.append({"scene": KAY + m, "pos": [x, 0.0, z], "yaw_deg": 0, "scale": 2.0, "cast_shadow": False})

    # Directional park signs at Central Square corners.
    for model, pos, yaw in [
        ("signage_arrow_stand_blue.gltf", [-15, 0.0, -15], 45),
        ("signage_arrow_stand_green.gltf", [15, 0.0, -15], 315),
        ("signage_arrows_right_yellow.gltf", [15, 0.0, 15], 180),
        ("signage_arrow_stand_blue.gltf", [-15, 0.0, 15], 135),
    ]:
        s.append({"scene": KAY + model, "pos": pos, "yaw_deg": yaw, "scale": 2.5, "cast_shadow": False})

    # Padded colourful carnival railings along the 4 main avenues.
    rail_models = ["railing_straight_padded_blue.gltf", "railing_straight_padded_red.gltf",
                   "railing_straight_padded_yellow.gltf", "railing_straight_padded_green.gltf"]
    for i, z in enumerate([-42, -32, 32, 42, 52]):
        rx = 15.5 if z < 0 else 10.5
        s.append({"scene": KAY + rail_models[i % 4], "pos": [-rx, 0.0, z], "yaw_deg": 90, "scale": 2.4, "cast_shadow": False})
        s.append({"scene": KAY + rail_models[(i + 2) % 4], "pos": [rx, 0.0, z], "yaw_deg": 90, "scale": 2.4, "cast_shadow": False})
    for i, x in enumerate([-56, -42, -32, 32, 42, 56]):
        s.append({"scene": KAY + rail_models[i % 4], "pos": [x, 0.0, -8.5], "yaw_deg": 0, "scale": 2.4, "cast_shadow": False})
        s.append({"scene": KAY + rail_models[(i + 1) % 4], "pos": [x, 0.0, 8.5], "yaw_deg": 0, "scale": 2.4, "cast_shadow": False})

    # Outer ring stunt boulevard: checkered finish gantries, tall arches, rainbow hoop tunnels & barriers.
    for pos, yaw in [
        ([0, 0.0, -132], 90), ([0, 0.0, 132], 90), ([-132, 0.0, 0], 0), ([132, 0.0, 0], 0),
    ]:
        s.append({"scene": KAY + "signage_finish_wide.gltf", "pos": pos, "yaw_deg": yaw, "scale": 3.4, "cast_shadow": False})

    for model, pos, yaw in [
        ("arch_tall_blue.gltf", [-132, 0.0, -70], 0), ("arch_tall_yellow.gltf", [-132, 0.0, 70], 0),
        ("arch_tall_red.gltf", [132, 0.0, -70], 0), ("arch_tall_green.gltf", [132, 0.0, 70], 0),
        ("arch_tall_red.gltf", [-70, 0.0, -132], 90), ("arch_tall_blue.gltf", [70, 0.0, -132], 90),
        ("arch_tall_green.gltf", [-70, 0.0, 132], 90), ("arch_tall_yellow.gltf", [70, 0.0, 132], 90),
    ]:
        s.append({"scene": KAY + model, "pos": pos, "yaw_deg": yaw, "scale": 3.2, "cast_shadow": False})

    # Rainbow stunt-hoop tunnels on the West & East outer ring straights.
    hoops = ["hoop_angled_yellow.gltf", "hoop_blue.gltf", "hoop_red.gltf", "hoop_green.gltf"]
    for i, z in enumerate([-45, -25, 25, 45]):
        s.append({"scene": KAY + hoops[i % 4], "pos": [-132, 0.0, z], "yaw_deg": 0, "scale": 3.5, "cast_shadow": False})
        s.append({"scene": KAY + hoops[(i + 2) % 4], "pos": [132, 0.0, z], "yaw_deg": 0, "scale": 3.5, "cast_shadow": False})

    # Colourful barriers framing the 4 ring corners and plazas.
    barriers = ["barrier_4x1x2_red.gltf", "barrier_4x1x2_blue.gltf", "barrier_4x1x2_yellow.gltf", "barrier_4x1x2_green.gltf"]
    for i, (x, z, yaw) in enumerate([
        (-142, -142, 45), (142, -142, 315), (-142, 142, 135), (142, 142, 225),
        (-28, 76, 30), (28, 76, 330), (-36, -68, 0), (36, -68, 0),
    ]):
        s.append({"scene": KAY + barriers[i % 4], "pos": [x, 0.0, z], "yaw_deg": yaw, "scale": 2.4, "cast_shadow": False})

    # Mario-style giant colourful pipes rising out of the grassy meadows.
    pipe_ends = ["pipe_end_green.gltf", "pipe_end_red.gltf", "pipe_end_blue.gltf", "pipe_end_yellow.gltf"]
    for i, (x, z) in enumerate([
        (-32, -32), (32, -32), (-32, 36), (32, 36),
        (-120, -18), (120, -18), (-120, 24), (120, 24),
        (-38, 114), (38, 114),
    ]):
        s.append({"scene": KAY + pipe_ends[i % 4], "pos": [x, 0.0, z], "yaw_deg": 0, "scale": 2.6, "cast_shadow": False})
    for model, pos, yaw in [
        ("pipe_180_A_green.gltf", [-64, 0.0, 30], 0),
        ("pipe_180_A_red.gltf", [64, 0.0, 30], 90),
        ("pipe_180_A_blue.gltf", [64, 0.0, -30], 0),
    ]:
        s.append({"scene": KAY + model, "pos": pos, "yaw_deg": yaw, "scale": 3.0, "cast_shadow": False})

    # Toy-block monuments, bouncy balls, spring pads, floating power-ups & gems in the meadows.
    blocks = ["platform_decorative_2x2x2_blue.gltf", "platform_decorative_2x2x2_red.gltf",
              "platform_decorative_2x2x2_yellow.gltf", "platform_decorative_2x2x2_green.gltf"]
    balls = ["ball_red.gltf", "ball_blue.gltf", "ball_yellow.gltf", "ball_green.gltf"]
    gems = ["power_yellow.gltf", "diamond_blue.gltf", "diamond_green.gltf", "power_blue.gltf"]
    for i, (x, z) in enumerate([
        (-52, 18), (52, 18), (-52, -14), (52, -14),
        (-32, 92), (32, 92), (-118, 66), (-118, 102),
    ]):
        s.append({"scene": KAY + blocks[i % 4], "pos": [x, 0.0, z], "yaw_deg": (i * 25) % 90, "scale": 2.0, "cast_shadow": False})
        s.append({"scene": KAY + blocks[(i + 1) % 4], "pos": [x, 4.0, z], "yaw_deg": (i * 45) % 90, "scale": 1.4, "cast_shadow": False})
        s.append({"scene": KAY + gems[i % 4], "pos": [x, 8.2, z], "yaw_deg": i * 40, "scale": 2.2, "cast_shadow": False})
        s.append({"scene": KAY + balls[i % 4], "pos": [x + 5.5, 2.2, z + 3.5], "yaw_deg": 0, "scale": 2.2, "cast_shadow": False})

    # Carnival scaffolding towers & decorative spring pads (live firing cannons live in EducationTownFunfair).
    for model, pos, yaw in [
        ("structure_A.gltf", [-116, 0.0, 22], 0), ("structure_B.gltf", [116, 0.0, 22], 90),
        ("structure_A.gltf", [116, 0.0, -24], 180), ("structure_B.gltf", [-28, 0.0, -112], 0),
        ("structure_C.gltf", [122, 0.0, 108], 0), ("structure_C.gltf", [-122, 0.0, 118], 90),
        ("spring_pad_yellow.gltf", [-22, 0.0, 48], 0), ("spring_pad_yellow.gltf", [22, 0.0, 48], 0),
    ]:
        s.append({"scene": KAY + model, "pos": pos, "yaw_deg": yaw, "scale": 2.8, "cast_shadow": False})

    # Central Square compass arrows & corner padded railings + floor buttons (sunk flush with road).
    for model, pos, yaw in [
        ("platform_arrow_4x4x1_yellow.gltf", [0, -1.45, -14], 0),
        ("platform_arrow_4x4x1_red.gltf", [0, -1.45, 14], 180),
        ("platform_arrow_4x4x1_blue.gltf", [-14, -1.45, 0], 90),
        ("platform_arrow_4x4x1_green.gltf", [14, -1.45, 0], 270),
        # Runway guide arrows before ramps, Skittles, Coin Street & Paint Workshop.
        ("platform_arrow_4x4x1_yellow.gltf", [-98, -1.45, -28], 0),
        ("platform_arrow_4x4x1_blue.gltf", [-58, -1.45, -28], 0),
        ("platform_arrow_4x4x1_blue.gltf", [-80, -1.45, 42], 180),
        ("platform_arrow_4x4x1_yellow.gltf", [48, -1.45, 80], 270),
        ("platform_arrow_4x4x1_red.gltf", [0, -1.45, 74], 180),
    ]:
        s.append({"scene": KAY + model, "pos": pos, "yaw_deg": yaw, "scale": 1.6, "cast_shadow": False})

    # Wooden lakefront piers & safety nets at Number Islands (NW).
    for x in (-112, -84, -72, -44):
        s.append({"scene": KAY + "floor_wood_4x4.gltf", "pos": [x, -0.25, -36], "yaw_deg": 0, "scale": 2.0, "cast_shadow": False})
    for model, pos, yaw in [
        ("safetynet_6x2x1_blue.gltf", [-118, 0.0, -34], 0),
        ("safetynet_6x2x1_yellow.gltf", [-38, 0.0, -34], 0),
        ("safetynet_6x2x1_red.gltf", [-92, 0.0, 121], 0),
        ("safetynet_6x2x1_green.gltf", [-68, 0.0, 121], 0),
    ]:
        s.append({"scene": KAY + model, "pos": pos, "yaw_deg": yaw, "scale": 2.2, "cast_shadow": False})

    # Giant carnival hammers at Skittles + giant windmill swipers at Rooftops plaza.
    for model, pos, yaw in [
        ("hammer_large_red.gltf", [-98, 0.0, 56], 0),
        ("hammer_large_blue.gltf", [-62, 0.0, 56], 180),
        ("swiper_quad_long_yellow.gltf", [80, 6.0, -118], 0),
        ("swiper_quad_long_green.gltf", [124, 6.0, -80], 90),
        ("lever_floor_base_blue.gltf", [-18, 0.0, -64], 0),
        ("button_base_yellow.gltf", [-10, 0.0, -58], 0),
        ("button_base_green.gltf", [10, 0.0, -58], 0),
    ]:
        s.append({"scene": KAY + model, "pos": pos, "yaw_deg": yaw, "scale": 2.4, "cast_shadow": False})

    # Numbered Rooftops: padded roof corner railings + decorative corner pillars & bracing.
    roof_specs = [
        (58, 10.0, -102, 9.0, "green"),
        (102, 16.0, -102, 9.0, "blue"),
        (102, 22.0, -58, 9.0, "red"),
        (58, 32.3, -58, 10.0, "yellow"),
    ]
    for rx, ry, rz, rad, col in roof_specs:
        for sx, sz, yaw in [(-1, -1, 0), (1, -1, 270), (1, 1, 180), (-1, 1, 90)]:
            s.append({"scene": KAY + f"railing_corner_padded_{col}.gltf",
                      "pos": [rx + sx * rad, ry, rz + sz * rad], "yaw_deg": yaw, "scale": 1.6, "cast_shadow": False})
    for x, z in [(46, -102), (114, -102), (114, -58), (46, -58)]:
        s.append({"scene": KAY + "pillar_2x2x8.gltf", "pos": [x, 0.0, z], "yaw_deg": 0, "scale": 1.4, "cast_shadow": False})
    for model, pos, yaw in [
        ("bracing_large_yellow.gltf", [46, 0.0, -70], 90),
        ("bracing_large_blue.gltf", [114, 0.0, -70], 90),
        ("bracing_large_red.gltf", [-20, 0.0, -72], 0),
        ("bracing_large_green.gltf", [20, 0.0, -72], 0),
    ]:
        s.append({"scene": KAY + model, "pos": pos, "yaw_deg": yaw, "scale": 2.2, "cast_shadow": False})

    # Paint Workshop (South Square): 4 colourful Willy-Wonka paint pipes feeding into the roof + paint buttons!
    for i, col in enumerate(["red", "blue", "green", "yellow"]):
        px = -6.0 + i * 4.0
        s.append({"scene": KAY + f"pipe_straight_A_{col}.gltf", "pos": [px, 1.5, 104.5], "yaw_deg": 0, "scale": 2.2, "cast_shadow": False})
        s.append({"scene": KAY + f"pipe_90_A_{col}.gltf", "pos": [px, 6.2, 104.5], "yaw_deg": 180, "scale": 2.2, "cast_shadow": False})
        s.append({"scene": KAY + f"button_base_{col}.gltf", "pos": [-9.0 + i * 6.0, 0.0, 77.5], "yaw_deg": 0, "scale": 1.5, "cast_shadow": False})
    s.append({"scene": KAY + "pipe_180_B_yellow.gltf", "pos": [0.0, 0.0, 112.0], "yaw_deg": 0, "scale": 3.5, "cast_shadow": False})
    s.append({"scene": KAY + "signage_arrows_left_blue.gltf", "pos": [38, 0.0, 68], "yaw_deg": 90, "scale": 2.4, "cast_shadow": False})
    s.append({"scene": KAY + "bomb_A_red.gltf", "pos": [116, 0.0, 66], "yaw_deg": 0, "scale": 2.0, "cast_shadow": False})
    s.append({"scene": KAY + "bomb_A_red.gltf", "pos": [116, 0.0, 94], "yaw_deg": 0, "scale": 2.0, "cast_shadow": False})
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
