#!/usr/bin/env python3
"""Writes `game/arenas/frost_pass/layout.json` (T-057). Plain Python 3, deterministic:
    python3 tools/assets/alpine_kit/make_layout.py
Point-symmetric: `both()` adds every piece at (x, z) and at (-x, -z) turned by 180 degrees.
Railway along X at Z = 0. Trees keep clear of every waypoint edge, pad, prop and building.
"""
import json
import math
import os
import random

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
OUT = os.path.join(ROOT, "game", "arenas", "frost_pass", "layout.json")
KIT = "res://assets/generated/alpine_kit/%s.glb"
HALF = 82.0
LAKE = (56.0, 38.0)
BRIDGE_X, BRIDGE_TOP, BRIDGE_HALF, RAMP_LEN = 46.0, 5.0, 5.0, 20.0

rnd = random.Random(57)
scenery, terrain, prefabs, pads, props, roads, blocks = [], [], [], [], [], [], []


def num(v):
    v = round(v, 2)
    return int(v) if v == int(v) else v


def yaw(a):
    return num((a + 180.0) % 360.0 - 180.0)


def both(fn, x, z, a=0.0, **kw):
    fn(x, z, a, **kw)
    fn(-x, -z, a + 180.0, **kw)


def piece(x, z, a, name, y=0.0, scale=1.0, keep=0.0, **extra):
    d = {"scene": KIT % name, "pos": [num(x), num(y), num(z)], "yaw_deg": yaw(a)}
    if scale != 1.0:
        d["scale"] = num(scale)
    d.update(extra)
    scenery.append(d)
    if keep:
        blocks.append((x, z, keep))


def solid(x, z, a, kind, y, size, mat, **extra):
    terrain.append({"type": kind, "pos": [num(x), num(y), num(z)], "size": size,
                    "yaw_deg": yaw(a), "material": mat, **extra})


def pad(x, z, a, kind, y=0.0):
    pads.append({"id": len(pads), "kind": kind, "pos": [num(x), num(y), num(z)]})
    blocks.append((x, z, 4.5))


def prop(x, z, a, kind, **extra):
    d = {"id": len(props), "kind": kind, "pos": [num(x), 0, num(z)], **extra}
    if kind == "gas_pump":
        d["yaw_deg"] = yaw(a)
    props.append(d)
    blocks.append((x, z, 3.0))


def road(x0, z0, x1, z1, width):
    roads.append({"pos": [num((x0 + x1) / 2), 0, num((z0 + z1) / 2)],
                  "size": [width, num(math.hypot(x1 - x0, z1 - z0))],
                  "yaw_deg": num(math.degrees(math.atan2(x1 - x0, z1 - z0))), "style": "snow"})


# --- Track, lake, bridges ------------------------------------------------------------------
prefabs.append({"scene": "ice_zone", "pos": [0, 0, 0], "yaw_deg": 0})
for k in range(8):
    piece(-70.0 + k * 20.0, 0.0, 90.0, "rail_track", cast_shadow=False)
both(piece, 80.5, 0.0, -90.0, name="tunnel_portal")
for sx in (1, -1):
    x = sx * BRIDGE_X
    piece(x, 0.0, 0.0, "bridge")
    solid(x, 0.0, 0.0, "box", BRIDGE_TOP - 0.25, [8, 0.5, 2 * BRIDGE_HALF], "concrete", hidden=True)
    for side in (1, -1):
        solid(x + side * 4.1, 0.0, 0.0, "box", BRIDGE_TOP + 0.45, [0.2, 0.9, 10.2], "concrete",
              hidden=True)
        solid(x, side * (BRIDGE_HALF + RAMP_LEN), 0.0 if side > 0 else 180.0, "ramp", 0.0,
              [8, BRIDGE_TOP, RAMP_LEN], "snow")
        solid(x, side * (BRIDGE_HALF - 0.4), 0.0, "box", 2.2, [8.5, 4.4, 0.8], "concrete",
              hidden=True)
    blocks += [(x, z, 6.5) for z in range(-27, 28, 3)]
both(solid, -22.0, 50.0, 0.0, kind="ramp", y=0.0, size=[7.5, 1.35, 7.0], mat="snow")

# --- Buildings and cover -------------------------------------------------------------------
both(piece, 65.0, 8.6, 180.0, name="station", keep=13.0)
both(piece, -8.0, 42.0, 0.0, name="chalet", keep=7.5)
both(piece, 56.0, 50.0, -90.0, name="chalet", keep=7.5)
both(piece, 24.0, 71.0, 180.0, name="chalet", keep=7.5)
for sx in (30.0, 40.0):                                       # both sides of the level crossings
    both(piece, sx, 4.2, 0.0, name="crossing_signal", keep=2.0)
    both(piece, sx, -4.2, 180.0, name="crossing_signal", keep=2.0)
for x, z, s in ((20.0, 33.0, 1.0), (-15.0, 24.0, 0.8), (28.0, 46.0, 1.1), (72.0, 26.0, 1.2),
                (-54.0, 34.0, 1.1), (-44.0, 68.0, 1.2), (72.0, 56.0, 1.0), (57.0, -8.0, 0.8)):
    both(piece, x, z, rnd.uniform(0, 360), name="snow_rock", scale=s, keep=3.5 * s)
for x, z, a in ((-15.0, 49.0, 20.0), (46.0, 45.0, -40.0), (14.0, 66.0, 0.0)):
    both(piece, x, z, a, name="snowman", keep=2.5)
both(solid, -58.0, 56.0, 0.0, kind="hill", y=0.0, size=[30, 3.2, 22], mat="snow")

# --- Perimeter: invisible walls behind ploughed snow banks --------------------------------
for a in (0.0, 90.0, 180.0, 270.0):
    r = math.radians(a)
    dx, dz = -math.sin(r), -math.cos(r)                       # outwards; the bank faces inwards
    solid(dx * HALF, dz * HALF, a, "box", 9.0, [2 * HALF + 1, 18, 1], "snow", hidden=True)
    side = a in (90.0, 270.0)
    for t in ((-75, -55, -35, -15, 15, 35, 55, 75) if side else range(-80, 81, 20)):
        piece(dx * (HALF + 1.5) + math.cos(r) * t, dz * (HALF + 1.5) - math.sin(r) * t, a,
              "snow_bank", cast_shadow=False)

# --- Pads and props ------------------------------------------------------------------------
pad(0.0, 0.0, 0.0, "special")
both(pad, BRIDGE_X, 0.0, kind="crate", y=BRIDGE_TOP)
both(pad, 30.0, -38.0, kind="crate")
both(pad, 64.0, 30.0, kind="crate")
both(pad, 70.0, -20.0, kind="repair")
both(pad, 36.0, 32.0, kind="boost")
both(pad, 14.0, 54.0, kind="boost")
for x, z in ((51.8, 21.0), (52.6, 22.4), (40.2, 12.0), (39.4, 13.4), (-14.0, 40.5), (-14.8, 42.0),
             (18.0, 40.0), (62.0, 45.0), (-30.0, 60.0), (-31.4, 61.0)):
    both(prop, x, z, kind="fuel_barrel")
prop(62.5, 56.0, 90.0, "gas_pump", drop="repair")
prop(-62.5, -56.0, 270.0, "gas_pump", drop="crate")

# --- Bot graph -----------------------------------------------------------------------------
nodes = {0: (0, 0, 0)}
MIRROR = {0: 0}
for i, p in enumerate(((0, 0, 26), (6, 0, 38), (0, 0, 62), (35, 0, 0), (35, 0, 22), (-35, 0, 22),
                       (46, 0, 30), (46, BRIDGE_TOP, 0), (-46, 0, 30), (60, 0, 26), (-62, 0, 16),
                       (38, 0, 56), (-37, 0, 48), (-22, 0, 56), (-22, 0, 27))):
    a, b = 2 * i + 1, 2 * i + 2
    nodes[a], nodes[b] = p, (-p[0], p[1], -p[2])
    MIRROR[a], MIRROR[b] = b, a
S, E, SPAWN, XING, SE, SW, FOOT, DECK, FOOT_W, OUT_E, OUT_W, COR_E, COR_W, TAKE, LAND = range(1, 31, 2)
edges = []


def link(a, b, kind="drive", oneway=False):
    for p, q in ((a, b), (MIRROR[a], MIRROR[b])):
        if any({e["a"], e["b"]} == {p, q} for e in edges):
            continue
        e = {"a": p, "b": q, "type": kind}
        if oneway:
            e["oneway"] = True
        edges.append(e)


for a, b in ((0, S), (0, XING), (S, E), (E, SPAWN), (S, SE), (S, LAND), (LAND, SW), (SE, XING),
             (SW, MIRROR[XING]), (SE, FOOT), (SW, FOOT_W), (FOOT, OUT_E), (FOOT_W, OUT_W),
             (SPAWN, COR_E), (COR_E, FOOT), (COR_E, SE), (SPAWN, COR_W), (COR_W, FOOT_W),
             (COR_W, SW), (SPAWN, TAKE), (COR_W, TAKE)):
    link(a, b)
link(FOOT, DECK, "ramp")
link(FOOT_W, MIRROR[DECK], "ramp")
link(TAKE, LAND, "jump", True)

for e in edges:
    (x0, _, z0), (x1, _, z1) = nodes[e["a"]], nodes[e["b"]]
    n = max(1, int(math.hypot(x1 - x0, z1 - z0) / 3.0))
    blocks += [(x0 + (x1 - x0) * k / n, z0 + (z1 - z0) * k / n, 5.0) for k in range(n + 1)]
for a, b, w in ((E, SPAWN, 6), (S, SE, 5), (SE, FOOT, 5), (SPAWN, COR_E, 5), (COR_E, FOOT, 5),
                (SPAWN, COR_W, 5), (COR_W, FOOT_W, 5)):
    for p, q in ((a, b), (MIRROR[a], MIRROR[b])):
        road(nodes[p][0], nodes[p][2], nodes[q][0], nodes[q][2], w)
road(35, 25, 35, -25, 6)
road(-35, 25, -35, -25, 6)

# --- Trees inside --------------------------------------------------------------------------
blocks += [(x, 0.0, 7.0) for x in range(-82, 83, 4)]


def on_lake(x, z):
    return (x / (LAKE[0] / 2 + 3)) ** 2 + (z / (LAKE[1] / 2 + 3)) ** 2 < 1.0


def at_start_camera(x, z):
    """Chase camera of a car on the spawn: 6.5 m behind it, two cars side by side in co-op."""
    return any(math.hypot(x - cx, z - 68.5) < 6.5 for cx in (-2.6, 0.0, 2.6))


planted = 0
for _ in range(4000):
    if planted >= 40:
        break
    x, z = rnd.uniform(-77, 77), rnd.uniform(4, 77)
    if on_lake(x, z) or any(math.hypot(x - bx, z - bz) < r for bx, bz, r in blocks):
        continue
    turn, pine = rnd.uniform(0, 360), rnd.choice(("snow_pine_a", "snow_pine_b"))
    scale = rnd.uniform(0.8, 1.15)
    planted += 1
    if at_start_camera(x, z):                  # skipped after the draws: every other tree stays put
        blocks += [(x, z, 3.4), (-x, -z, 3.4)]
        continue
    both(piece, x, z, turn, name=pine, scale=scale, keep=3.4)

# --- Slopes outside, with forest -----------------------------------------------------------
HILLS = []


def slope(x, z, a, size, crest=(0.0, 0.0)):
    turned = (-crest[0], -crest[1]) if abs(a) > 1 else crest
    HILLS.append((x, z, size, turned))
    solid(x, z, 0.0, "hill", 0.0, size, "snow", crest=list(turned))


for x, z, w, h, d, c in ((126, 0, 84, 30, 96, (6, 0)), (128, 74, 84, 40, 90, (8, 8)),
                         (134, -70, 92, 34, 86, (6, -6)), (62, 134, 104, 44, 96, (4, 10)),
                         (-14, 132, 96, 30, 90, (0, 8)), (-84, 140, 100, 38, 104, (-6, 8))):
    both(slope, x, z, 0.0, size=[w, h, d], crest=c)


def ground(x, z):
    """Same formula as `ArenaBuilder.hill_height`."""
    best = 0.0
    for hx, hz, (w, h, d), (cx, cz) in HILLS:
        px, pz = x - hx - cx, z - hz - cz
        dist = math.hypot(px, pz)
        if dist < 1e-4:
            return h
        ux, uz, ax, az = px / dist, pz / dist, w / 2, d / 2
        qa = (ux / ax) ** 2 + (uz / az) ** 2
        qb = 2 * (cx * ux / ax ** 2 + cz * uz / az ** 2)
        qc = (cx / ax) ** 2 + (cz / az) ** 2 - 1
        t = dist / ((-qb + math.sqrt(max(0.0, qb * qb - 4 * qa * qc))) / (2 * qa))
        if t < 1:
            best = max(best, (h + 0.15) * (math.cos(math.pi * t) + 1) / 2 - 0.15)
    return best


forest = []
for _ in range(9000):
    if len(forest) >= 170:
        break
    x, z = rnd.uniform(-150, 150), rnd.uniform(-150, 150)
    if max(abs(x), abs(z)) < 91 or (abs(z) < 12 and abs(x) < 102):
        continue
    if any(math.hypot(x - a, z - b) < 4.5 for a, b in forest):
        continue
    forest.append((x, z))
    piece(x, z, rnd.uniform(0, 360), rnd.choice(("snow_pine_a", "snow_pine_a", "snow_pine_b")),
          y=ground(x, z) - 0.2, scale=rnd.uniform(1.0, 1.7), cast_shadow=False)

layout = {
    "id": "arena:frost_pass", "name_key": "ARENA_FROST_PASS", "size_m": [164, 164],
    "notes": "Written by tools/assets/alpine_kit/make_layout.py - edit the script, not this file.",
    "ground": {"size_m": 1600, "material": "snow"},
    "spawns": [{"slot": 0, "pos": [0, 1.2, 62], "yaw_deg": 0},
               {"slot": 1, "pos": [0, 1.2, -62], "yaw_deg": 180}],
    "pads": pads, "props": props, "terrain": terrain, "prefabs": prefabs, "scenery": scenery,
    "waypoints": {"nodes": [{"id": i, "pos": list(p)} for i, p in sorted(nodes.items())],
                  "edges": edges},
    "roads": roads,
}
with open(OUT, "w", encoding="utf-8") as f:
    f.write("{\n")
    items = list(layout.items())
    for i, (key, value) in enumerate(items):
        if isinstance(value, list) and value and isinstance(value[0], dict):
            body = "[\n" + ",\n".join("  " + json.dumps(v) for v in value) + "\n ]"
        else:
            body = json.dumps(value)
        f.write(" %s: %s%s\n" % (json.dumps(key), body, "," if i < len(items) - 1 else ""))
    f.write("}\n")
print(f"wrote {OUT}: {len(scenery)} scenery ({planted * 2} trees inside), {len(props)} props, "
      f"{len(nodes)} nodes, {len(edges)} edges, {len(roads)} roads")
