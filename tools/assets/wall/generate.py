"""Concrete barrier wall segment matching `arenas/prefabs/wall.tscn` (T-007c): 40 m x 3 m x 1 m,
centred on X, base at y = 0, split into 8 panels with chamfered caps and slight seeded height
variation. Budget: 2000 triangles."""
import os
import random
import sys

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
import _blender_common as bc  # noqa: E402

SEED = 77
LENGTH, HEIGHT, THICK, PANELS, GAP, CAP = 40.0, 3.0, 1.0, 8, 0.12, 0.18
BUDGET = 2000


def box_panel(verts, faces, x0, x1, h):
    t = THICK / 2
    # Bottom 4 + shoulder 4 + top 4 (chamfered cap).
    rings = [(0.0, t), (h - CAP, t), (h, t - CAP)]
    base = len(verts)
    for (z, d) in rings:
        verts += [(x0, -d, z), (x1, -d, z), (x1, d, z), (x0, d, z)]
    for r in range(2):
        for i in range(4):
            a, b = base + r * 4 + i, base + r * 4 + (i + 1) % 4
            faces.append((a, b, b + 4, a + 4))
    faces.append((base + 11, base + 10, base + 9, base + 8))
    faces.append((base + 0, base + 1, base + 2, base + 3))


def build():
    rnd = random.Random(SEED)
    verts, faces = [], []
    width = LENGTH / PANELS
    for p in range(PANELS):
        x0 = -LENGTH / 2 + p * width + GAP / 2
        box_panel(verts, faces, x0, x0 + width - GAP, HEIGHT + rnd.uniform(-0.06, 0.06))
    obj = bc.flat_object("wall", verts, faces)
    bc.export(obj, os.path.join(bc.out_dir(), "wall.glb"), BUDGET)


bc.reset_scene()
build()
