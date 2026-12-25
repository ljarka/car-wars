#!/usr/bin/env python3
"""Writes `game/arenas/paradise_island/layout.json` (T-060). Python 3 + numpy, deterministic:
    python3 tools/assets/island_kit/make_layout.py
Run it before `./scripts/build-assets.sh island_terrain` (trails and shade are painted from it).
Point-symmetric: `both()` adds every piece at (x, z) and at (-x, -z) turned by 180 degrees.
Every height comes from `island_terrain/_shape.py`, the same function as the height map.
"""
import json
import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "island_terrain"))
import _shape as shape

OUT = os.path.join(HERE, "..", "..", "..", "game", "arenas", "paradise_island", "layout.json")
KIT = "res://assets/generated/island_kit/%s.glb"
DATA = "res://assets/generated/island_terrain/"

rnd = random.Random(60)
scenery, terrain, prefabs, pads, props, blocks = [], [], [], [], [], []


def num(v):
    v = round(float(v), 2)
    return int(v) if v == int(v) else v


def yaw(a):
    return num((a + 180.0) % 360.0 - 180.0)


def ground(x, z):
    return float(shape.height(x, z))


def both(fn, x, z, a=0.0, **kw):
    fn(x, z, a, **kw)
    fn(-x, -z, a + 180.0, **kw)


def piece(x, z, a, name, y=None, scale=1.0, keep=0.0, **extra):
    d = {"scene": KIT % name, "pos": [num(x), num(ground(x, z) if y is None else y), num(z)], "yaw_deg": yaw(a)}
    if scale != 1.0:
        d["scale"] = num(scale)
    d.update(extra)
    scenery.append(d)
    if keep:
        blocks.append((x, z, keep))


def solid(x, z, a, y, size, kind="box", mat="rock"):
    terrain.append({"type": kind, "pos": [num(x), num(y), num(z)], "size": [num(s) for s in size],
                    "yaw_deg": yaw(a), "material": mat, "hidden": True})


def offset(x, z, a, dx, dz):
    """World position of the local point (dx, dz) of a piece turned by `a` degrees."""
    r = math.radians(a)
    return x + dx * math.cos(r) + dz * math.sin(r), z - dx * math.sin(r) + dz * math.cos(r)


def pad(x, z, a, kind):
    pads.append({"id": len(pads), "kind": kind, "pos": [num(x), num(ground(x, z) + 0.02), num(z)]})
    blocks.append((x, z, 4.5))


def barrel(x, z, a):
    props.append({"id": len(props), "kind": "fuel_barrel", "pos": [num(x), num(ground(x, z)), num(z)]})
    blocks.append((x, z, 3.0))


# --- Sea, waterfalls, invisible ring on the reef -------------------------------------------
prefabs.append({"scene": "ocean", "pos": [0, num(shape.SEA), 0], "yaw_deg": 0})
both(lambda x, z, a: prefabs.append({"scene": "waterfall", "pos": [0, 0, 0], "yaw_deg": yaw(a)}), 0, 0)
RING = 40
for k in range(RING):
    a = 360.0 * k / RING
    solid(math.sin(math.radians(a)) * shape.WALL_R, math.cos(math.radians(a)) * shape.WALL_R, a, 8.0,
          [2 * shape.WALL_R * math.tan(math.pi / RING) + 0.6, 20, 1])

# --- Landmarks -----------------------------------------------------------------------------
ARCH = (47.0, 27.5, 58.0)


def arch(x, z, a):
    y = ground(x, z)
    piece(x, z, a, "rock_arch", y=y - 0.1)
    for side in (-1, 1):
        px, pz = offset(x, z, a, side * 6.35, 0.0)
        solid(px, pz, a, y + 2.4, [2.9, 5.6, 4.6])
        blocks.append((px, pz, 4.5))
    solid(x, z, a, y + 6.6, [9.0, 1.7, 2.6])


def ship(x, z, a, name):
    piece(x, z, a, name)
    for dz, w, length in ((3.4, 6.2, 7.6), (-3.0, 4.2, 5.2), (-6.6, 1.6, 3.0)):
        px, pz = offset(x, z, a, 0.0, dz)
        solid(px, pz, a, ground(x, z) + 1.6, [w, 5.0, length], mat="ramp")
    blocks.extend((*offset(x, z, a, 0.0, dz), 6.0) for dz in (-6, -2, 2, 6))


both(arch, ARCH[0], ARCH[1], ARCH[2])
ship(30.0, 57.5, -62.0, "wreck_bow")
ship(-30.0, -57.5, 118.0, "wreck_stern")


def ramp(x, z, a):
    solid(x, z, a, ground(x, z), [7.5, 1.35, 7.0], kind="ramp", mat="ramp")
    piece(x, z, a, "plank_ramp")
    blocks.extend((*offset(x, z, a, 0.0, -dz), 6.0) for dz in range(-6, 16, 3))


both(ramp, -15.0, 50.0, 0.0)
for x, z, s in ((9.8, 13.2, 0.75), (-10.2, 13.6, 0.85), (17.0, 29.0, 0.55), (27.0, 35.0, 1.05), (57.0, -3.5, 0.9),
                (60.0, 27.0, 1.0), (-61.5, 18.0, 0.8), (-46.0, 50.0, 1.1)):
    both(piece, x, z, rnd.uniform(0, 360), name="shore_rock", scale=s, keep=3.4 * s,
         y=ground(x, z) - 0.15 * s)
for x, z, a in ((8.0, 64.0, 25.0), (-34.0, 58.0, -50.0), (66.0, 8.0, 80.0), (62.5, -20.0, 130.0)):
    both(piece, x, z, a, name="drift_log", keep=3.0)

# --- Pads and props ------------------------------------------------------------------------
pad(0.0, 0.0, 0.0, "special")
both(pad, shape.MOUND[0], shape.MOUND[1], kind="crate")
both(pad, 24.0, 24.0, kind="crate")
both(pad, 57.0, 13.0, kind="crate")
both(pad, 50.0, -18.0, kind="repair")
both(pad, 43.0, 0.0, kind="boost")
both(pad, 10.0, 44.0, kind="boost")
for x, z in ((38.0, 27.5), (37.0, 29.2), (18.0, 13.0), (-20.0, 30.5), (-21.4, 31.6), (38.0, 53.0), (39.6, 51.8),
             (-46.0, 8.0), (4.0, 41.0), (52.0, -8.0)):
    both(barrel, x, z)

# --- Bot graph -----------------------------------------------------------------------------
flat = [(0, 0), (0, 33), (0, 57), (34, 0), (24, 18), (-22, 20), (38, 18), (56, 5), (shape.MOUND[0], shape.MOUND[1]),
        (34, 42), (-30, 46), (-55, 34), (-15, 56), (-15, 33), (55.5, 32.8)]
nodes, MIRROR = {}, {0: 0}
for i, (x, z) in enumerate(flat):
    for k, s in ((max(0, 2 * i - 1), 1), (2 * i, -1)):
        nodes[k] = (s * x, max(0.0, ground(x, z)) if (x, z) != (0, 0) else ground(0, 0), s * z)
        MIRROR[k] = max(0, 2 * i - 1) if s < 0 else 2 * i
S, SPAWN, FOOT, QE, QW, IN, BEACH_E, TOP, COR_E, COR_W, OUT_W, TAKE, LAND, OUT_E = range(1, 28, 2)
edges = []


def link(a, b, kind="drive", oneway=False):
    for p, q in ((a, b), (MIRROR[a], MIRROR[b])):
        if any({e["a"], e["b"]} == {p, q} for e in edges):
            continue
        e = {"a": p, "b": q, "type": kind}
        if oneway:
            e["oneway"] = True
        edges.append(e)


for a, b in ((S, SPAWN), (S, QE), (S, QW), (S, COR_E), (QE, FOOT), (QE, IN), (IN, FOOT), (IN, BEACH_E),
             (QW, MIRROR[FOOT]), (FOOT, BEACH_E), (QE, COR_E), (COR_E, SPAWN), (IN, OUT_E), (OUT_E, BEACH_E),
             (COR_W, OUT_W), (COR_W, SPAWN), (OUT_W, MIRROR[BEACH_E]), (COR_W, LAND), (LAND, S), (LAND, QW),
             (SPAWN, TAKE), (COR_W, TAKE), (BEACH_E, MIRROR[OUT_W])):
    link(a, b)
link(FOOT, 0, "ramp")
link(QW, TOP, "ramp")
link(COR_W, TOP, "ramp")
link(TOP, OUT_W, "ramp")
link(TAKE, LAND, "jump", True)

for e in edges:
    (x0, _, z0), (x1, _, z1) = nodes[e["a"]], nodes[e["b"]]
    n = max(1, int(math.hypot(x1 - x0, z1 - z0) / 3.0))
    blocks += [(x0 + (x1 - x0) * k / n, z0 + (z1 - z0) * k / n, 4.6) for k in range(n + 1)]

# --- Plants --------------------------------------------------------------------------------
SPAWN_Z = 57.0
blocks += [(x, SPAWN_Z + 6.5, 6.5) for x in (-2.6, 0.0, 2.6)]          # start cameras


def free(x, z, r=0.0):
    return all(math.hypot(x - bx, z - bz) >= max(br, r) for bx, bz, br in blocks)


def coast(x, z):
    return float(shape.coast_radius(x, z)) - math.hypot(x, z)


def scatter(count, names, keep, rule, scales, solid_piece, clear=0.0, tries=9000, **extra):
    done = 0
    for _ in range(tries):
        if done >= count:
            break
        x, z = rnd.uniform(-76, 76), rnd.uniform(0, 76)
        if not rule(x, z) or (solid_piece and (not free(x, z) or shape.pool_field(x, z) < 1.25)):
            continue
        if not solid_piece and any(math.hypot(x - a, z - b) < clear for a, b in small):
            continue
        done += 1
        both(piece, x, z, rnd.uniform(0, 360), name=rnd.choice(names), scale=rnd.uniform(*scales),
             keep=keep, y=ground(x, z) - 0.04, **extra)
        small.append((x, z))
        small.append((-x, -z))
    return done


small = []


def edge(x, z):
    return min((math.hypot(x - bx, z - bz) - br for bx, bz, br in blocks), default=9.0)


def flat_top(x, z):
    return float(shape.hill(x, z)) < 0.3


# Palms: a ring behind the beach, groves inland; bushes and ferns gather at their feet.
palms = scatter(34, ("palm_a", "palm_b", "palm_b"), 3.4, lambda x, z: 7.0 < coast(x, z) < 19.0, (0.85, 1.15), True)
palms += scatter(24, ("palm_a", "palm_a", "palm_b", "palm_c"), 3.2,
                 lambda x, z: coast(x, z) >= 19.0 and flat_top(x, z), (0.8, 1.2), True)
trunks = [(s["pos"][0], s["pos"][2]) for s in scenery if "palm_" in s["scene"]]


def near_palm(x, z):
    return min(math.hypot(x - a, z - b) for a, b in trunks) < 3.0


def lush(x, z):
    return shape.vegetation(x, z) > 0.5 and edge(x, z) > -3.4 and shape.pool_field(x, z) > 1.25


def trail_free(x, z):
    return all(math.hypot(x - bx, z - bz) > 3.2 for bx, bz, br in blocks if br == 4.6) and \
        all(math.hypot(x - p["pos"][0], z - p["pos"][2]) > 2.6 for p in pads + props)


def pool_rim(x, z):
    return 1.18 < shape.pool_field(x, z) < 1.5 and float(shape.hill(x, z)) < 0.4


scatter(16, ("jungle_bush", "fern"), 0, lambda x, z: pool_rim(x, z) and trail_free(x, z), (0.8, 1.25), False, 1.3)
scatter(60, ("jungle_bush", "fern"), 0,
        lambda x, z: lush(x, z) and near_palm(x, z) and trail_free(x, z), (0.7, 1.3), False, 1.4)
scatter(26, ("jungle_bush", "jungle_bush", "fern"), 0,
        lambda x, z: 1.2 < float(shape.hill(x, z)) < 4.6 and abs(z) > 8.0 and trail_free(x, z), (0.7, 1.2), False, 1.6)
scatter(110, ("beach_grass",), 0,
        lambda x, z: 0.12 < shape.vegetation(x, z) < 0.95 and coast(x, z) > 8 and trail_free(x, z), (0.7, 1.3),
        False, 0.8, visibility_end_m=60)

# --- Sea stacks and rocks outside the reef -------------------------------------------------
for x, z, name, s, a in ((150, -96, "sea_stack_a", 1.0, 20), (176, -62, "sea_stack_b", 0.9, 140), (128, -126, "sea_stack_b", 0.55, 60),
                         (-168, -120, "sea_stack_a", 1.15, 200), (-196, -84, "sea_stack_b", 1.2, 10),
                         (-132, 150, "sea_stack_b", 0.8, 80), (-160, 118, "sea_stack_a", 0.75, 300),
                         (60, 190, "sea_stack_a", 0.95, 110), (96, 176, "sea_stack_b", 0.7, 30), (240, 70, "sea_stack_a", 1.3, 250),
                         (30, -230, "sea_stack_a", 1.25, 75), (-20, -205, "sea_stack_b", 0.8, 190)):
    piece(x, z, a, name, y=shape.SEA, scale=s, cast_shadow=False)
for k in range(13):                                                    # reef heads in the surf
    a = math.tau * (k + rnd.uniform(-0.3, 0.3)) / 26
    r = rnd.uniform(87.5, 90.0)
    both(piece, r * math.cos(a), r * math.sin(a), rnd.uniform(0, 360), name="shore_rock", y=shape.SEA - 0.75,
         scale=rnd.uniform(0.6, 1.25), cast_shadow=False)

layout = {
    "id": "arena:paradise_island", "name_key": "ARENA_PARADISE_ISLAND", "size_m": [172, 172],
    "notes": "Written by tools/assets/island_kit/make_layout.py - edit the script, not this file.",
    "ground": {"size_m": 2 * shape.HALF, "material": "island", "heightmap": DATA + "island_height.exr"},
    "spawns": [{"slot": 0, "pos": [0, 1.2, SPAWN_Z], "yaw_deg": 0},
               {"slot": 1, "pos": [0, 1.2, -SPAWN_Z], "yaw_deg": 180}],
    "pads": pads, "props": props, "terrain": terrain, "prefabs": prefabs, "scenery": scenery,
    "waypoints": {"nodes": [{"id": i, "pos": [num(c) for c in p]} for i, p in sorted(nodes.items())],
                  "edges": edges},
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
print(f"wrote {os.path.normpath(OUT)}: {len(scenery)} scenery ({palms * 2} palms), {len(props)} props, "
      f"{len(pads)} pads, {len(nodes)} nodes, {len(edges)} edges")
