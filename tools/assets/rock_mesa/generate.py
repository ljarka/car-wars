"""Low-poly flat-shaded mesa / rock (T-007c). Seeded ring-extrusion: a jagged footprint, a
slightly smaller jagged top and a crown cap, ~8 m wide x 4 m tall. Budget: 2000 triangles."""
import math
import os
import random
import sys

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
import _blender_common as bc  # noqa: E402

SEED = 4242
SIDES = 14
RINGS = [(0.0, 4.0), (1.2, 3.8), (2.6, 3.3), (3.6, 3.0), (4.0, 2.4)]  # (height, radius)
BUDGET = 2000


def build():
    rnd = random.Random(SEED)
    jitter = [rnd.uniform(0.75, 1.15) for _ in range(SIDES)]
    verts, faces = [], []
    for ring, (z, r) in enumerate(RINGS):
        for i in range(SIDES):
            a = 2 * math.pi * i / SIDES + rnd.uniform(-0.08, 0.08)
            rr = r * jitter[i] * rnd.uniform(0.93, 1.07)
            verts.append((rr * math.cos(a), rr * math.sin(a), z + rnd.uniform(-0.15, 0.15) * ring))
    for ring in range(len(RINGS) - 1):
        for i in range(SIDES):
            a, b = ring * SIDES + i, ring * SIDES + (i + 1) % SIDES
            faces.append((a, b, b + SIDES, a + SIDES))
    top = len(verts)
    verts.append((0.0, 0.0, RINGS[-1][0] + 0.2))
    last = (len(RINGS) - 1) * SIDES
    for i in range(SIDES):
        faces.append((last + i, last + (i + 1) % SIDES, top))
    obj = bc.flat_object("rock_mesa", verts, faces)
    bc.export(obj, os.path.join(bc.out_dir(), "rock_mesa.glb"), BUDGET)


bc.reset_scene()
build()
