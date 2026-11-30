"""Jump ramp matching `arenas/prefabs/ramp.tscn` (T-007c): low edge at the origin, rises 2.5 m
over 10 m toward Godot -Z (Blender +Y), 8 m wide, solid wedge with a chamfered lip at the top. Budget: 2000 triangles."""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
import _blender_common as bc  # noqa: E402

LENGTH, HEIGHT, WIDTH, LIP = 10.0, 2.5, 8.0, 0.35
BUDGET = 2000


def build():
    hw = WIDTH / 2
    # Wedge cross-section (y, z): low edge -> high edge -> lip -> back foot. Top face matches the
    # prefab's collision slab; the back is solid so the ramp no longer floats.
    profile = [(0.0, 0.0), (LENGTH, HEIGHT), (LENGTH + LIP, HEIGHT - LIP), (LENGTH + LIP, 0.0)]
    verts = [(x, y, z) for x in (-hw, hw) for (y, z) in profile]
    n = len(profile)
    faces = [tuple(range(n - 1, -1, -1)), tuple(range(n, 2 * n))]
    for i in range(n):
        a, b = i, (i + 1) % n
        faces.append((a, b, b + n, a + n))
    obj = bc.flat_object("ramp", verts, faces)
    bc.export(obj, os.path.join(bc.out_dir(), "ramp.glb"), BUDGET)


bc.reset_scene()
build()
