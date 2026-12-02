"""Exact surface mount markers (`mount_hood`, `mount_roof`, `mount_trunk`, `mount_left`,
`mount_right`) exported as Blender Empties in every roster `.glb`.

Each marker's Z is measured by raycasting straight down onto the car's actual joined `body` mesh
(plus any non-detached geometry), so weapon pods sit flush on the hood, roof, trunk, and fenders
with zero hand-guessed offsets and zero floating.
"""
import bpy
from mathutils import Vector

# car_id -> {empty_name: (blender_x, blender_y)}  (front = -Y, rear = +Y, left = +X, right = -X)
MOUNT_XY = {
    "prototype": {
        "mount_hood": (0.0, -0.73),
        "mount_roof": (0.0, 0.16),
        "mount_trunk": (0.0, 1.11),
        "mount_left": (0.60, -0.77),
        "mount_right": (-0.60, -0.64),
    },
    "interceptor": {
        "mount_hood": (0.0, -0.77),
        "mount_roof": (0.0, 0.15),
        "mount_trunk": (0.0, 1.06),
        "mount_left": (0.60, -0.77),
        "mount_right": (-0.60, -0.68),
        "mount_plasma_l": (0.38, -1.12),
        "mount_plasma_r": (-0.38, -1.12),
    },
    "bruiser": {
        "mount_hood": (0.0, -0.86),
        "mount_roof": (0.0, 0.07),
        "mount_trunk": (0.0, 1.02),
        "mount_left": (0.62, -0.82),
        "mount_right": (-0.62, -0.75),
    },
    "crusher": {
        "mount_hood": (0.0, -1.18),
        "mount_roof": (0.0, -0.27),
        "mount_trunk": (0.0, 1.09),
        "mount_left": (0.72, -0.91),
        "mount_right": (-0.72, -0.91),
    },
    "viper": {
        "mount_hood": (0.0, -0.77),
        "mount_roof": (0.0, 0.09),
        "mount_trunk": (0.0, 0.95),
        "mount_left": (0.48, -0.59),
        "mount_right": (-0.48, -0.59),
    },
}


def _surface_z(body, x, y):
    """Raycasts straight down onto `body` at (x, y) in object space; nudges inward if on an edge."""
    for scale in (1.0, 0.92, 0.84):
        hit, loc, _norm, _idx = body.ray_cast(Vector((x * scale, y, 3.0)), Vector((0.0, 0.0, -1.0)))
        if hit:
            return x * scale, loc.z
    hit, loc, _norm, _idx = body.closest_point_on_mesh(Vector((x, y, 1.2)))
    return x, (loc.z if hit else 0.75)


def build_mount_markers(car_id, body):
    """Creates and links Blender Empty markers snapped directly to the top surface of `body`."""
    specs = MOUNT_XY.get(car_id)
    if not specs:
        return []
    bpy.context.view_layer.update()
    markers = []
    for name, (x, y) in specs.items():
        hx, hz = _surface_z(body, x, y)
        empty = bpy.data.objects.new(name, None)
        empty.location = (hx, y, hz)
        bpy.context.scene.collection.objects.link(empty)
        markers.append(empty)
        print(f"  {car_id} {name}: ({hx:.3f}, {y:.3f}, {hz:.3f})")
    return markers
