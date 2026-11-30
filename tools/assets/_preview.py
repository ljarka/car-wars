"""Blender preview renders for generated assets (local look-dev aid, never shipped).

`render_views(path_prefix, target_z, distance)` renders a 3/4 front, 3/4 rear and side view of
everything in the scene on a warm desert ground under a low golden sun (Eevee).
"""
import math

import bpy


def _world():
    world = bpy.data.worlds.new("preview")
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    sky = world.node_tree.nodes.new("ShaderNodeTexSky")
    try:
        sky.sky_type = "MULTIPLE_SCATTERING"
    except TypeError:
        sky.sky_type = "NISHITA"
    sky.sun_elevation = math.radians(14.0)
    sky.sun_rotation = math.radians(210.0)
    world.node_tree.links.new(sky.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = 0.35
    bpy.context.scene.world = world


def _ground():
    bpy.ops.mesh.primitive_plane_add(size=60.0, location=(0, 0, 0))
    plane = bpy.context.active_object
    mat = bpy.data.materials.new("ground")
    mat.use_nodes = True
    mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.42, 0.27, 0.15, 1)
    mat.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.95
    plane.data.materials.append(mat)


def _sun():
    light = bpy.data.lights.new("sun", "SUN")
    light.energy = 4.0
    light.color = (1.0, 0.82, 0.62)
    light.angle = math.radians(2.0)
    obj = bpy.data.objects.new("sun", light)
    obj.rotation_euler = (math.radians(68.0), 0.0, math.radians(35.0))
    bpy.context.scene.collection.objects.link(obj)


def render_views(prefix, target_z=0.6, distance=5.2, views=None):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 960
    scene.render.resolution_y = 600
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    _world()
    _ground()
    _sun()
    cam_data = bpy.data.cameras.new("cam")
    cam_data.lens = 50
    cam = bpy.data.objects.new("cam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    views = views or {"front": -35.0, "rear": 145.0, "side": 90.0}
    from mathutils import Vector
    for label, yaw in views.items():
        a = math.radians(yaw)
        # front of the car is -Y: yaw 0 looks at the nose from straight ahead
        cam.location = (distance * math.sin(a), -distance * math.cos(a), target_z + 1.3)
        direction = Vector((0, 0, target_z)) - cam.location
        cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = f"{prefix}_{label}.png"
        bpy.ops.render.render(write_still=True)
        print("preview", scene.render.filepath)
