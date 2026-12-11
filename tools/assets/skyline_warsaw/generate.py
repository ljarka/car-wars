"""Warsaw horizon panorama (T-046): a 3D stylised city rendered in Cycles through an
equirectangular camera, so faces are lit by the arena's sun, glass reflects the sky and distance
haze is real aerial perspective. Replaces the flat T-038 painting for Warsaw only (the other arenas
keep `tools/assets/skyline/`). Output: `warsaw_skyline.png`, 8192 x 512 RGBA, one full turn,
rows from -1 deg to +21.5 deg elevation (`warsaw_palette.tres`: base -1, span 22.5). The sky is
transparent; `look_sky.gdshader` draws it. Column u matches the shader:
u = atan(dir.x, dir.z) / TAU + 0.5 (Godot), checked with markers by `CARWARS_SKY_MARKERS=1`.
Own work, CC0.

Run via: ./scripts/build-assets.sh skyline_warsaw   (CARWARS_SKY_PREVIEW=1: 2048 x 128, fast)
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bpy
import numpy as np
from mathutils import Vector

import _city
import _mats

W, H = 8192, 512
BASE_DEG, SPAN_DEG = -1.0, 22.5
CAM_Z = 12.0
# Godot sun (`warsaw_palette.tres`): elevation 52, azimuth 35 -> toward-sun (0.353, 0.788, 0.505);
# Blender = (gx, -gz, gy).
SUN_TO = Vector((0.353, -0.505, 0.788)).normalized()


def _out_dir():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    return argv[0] if argv else os.getcwd()


def _scene(preview):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    prefs = bpy.context.preferences.addons["cycles"].preferences
    try:
        prefs.compute_device_type = "METAL"
        prefs.get_devices()
        for dev in prefs.devices:
            dev.use = True
        sc.cycles.device = "GPU"
    except (TypeError, ValueError):
        sc.cycles.device = "CPU"
    sc.cycles.samples = 16 if preview else 64
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 4
    sc.cycles.seed = 46
    sc.render.film_transparent = True
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "None"
    sc.view_settings.exposure = 0.0
    w = W // 4 if preview else W
    sc.render.resolution_x = w
    sc.render.resolution_y = w // 2
    sc.render.resolution_percentage = 100
    # Render only the band of rows we keep (full equirect is 180 deg tall).
    sc.render.use_border = True
    sc.render.use_crop_to_border = False
    sc.render.border_min_x, sc.render.border_max_x = 0.0, 1.0
    sc.render.border_min_y = (90.0 + BASE_DEG) / 180.0 - 0.004
    sc.render.border_max_y = (90.0 + BASE_DEG + SPAN_DEG) / 180.0 + 0.004
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"

    cam_data = bpy.data.cameras.new("pano")
    cam_data.type = "PANO"
    cam_data.panorama_type = "EQUIRECTANGULAR"
    cam_data.clip_start, cam_data.clip_end = 1.0, 20000.0   # the default (1 km) hid the centre
    cam = bpy.data.objects.new("pano", cam_data)
    cam.location = (0, 0, CAM_Z)
    cam.rotation_euler = (math.pi / 2, 0, 0)
    sc.collection.objects.link(cam)
    sc.camera = cam

    sun_data = bpy.data.lights.new("sun", "SUN")
    sun_data.energy = 3.6
    sun_data.angle = math.radians(1.0)
    sun_data.color = (1.0, 0.96, 0.88)
    sun = bpy.data.objects.new("sun", sun_data)
    sun.rotation_euler = (-SUN_TO).to_track_quat("-Z", "Y").to_euler()
    sc.collection.objects.link(sun)

    world = bpy.data.worlds.new("sky")
    world.use_nodes = True
    nt = world.node_tree
    nt.nodes.clear()
    sky = nt.nodes.new("ShaderNodeTexSky")
    sky.sky_type = "NISHITA" if "NISHITA" in [i.identifier for i in sky.bl_rna.properties["sky_type"].enum_items] \
        else sky.sky_type
    if hasattr(sky, "sun_disc"):
        sky.sun_disc = False
    if hasattr(sky, "sun_elevation"):
        sky.sun_elevation = math.asin(SUN_TO.z)
        sky.sun_rotation = math.atan2(SUN_TO.x, SUN_TO.y)
    bg = nt.nodes.new("ShaderNodeBackground")
    bg.inputs["Strength"].default_value = 0.35
    out = nt.nodes.new("ShaderNodeOutputWorld")
    nt.links.new(sky.outputs[0], bg.inputs[0])
    nt.links.new(bg.outputs[0], out.inputs[0])
    sc.world = world
    return sc


def _markers():
    """Debug: red cube at u = 0.25, green at u = 0.5, blue at u = 0.75 (300 m out)."""
    for u, col in ((0.25, (1, 0, 0, 1)), (0.5, (0, 1, 0, 1)), (0.75, (0, 0, 1, 1))):
        m = bpy.data.materials.new("mk%.2f" % u)
        m.use_nodes = True
        e = m.node_tree.nodes.new("ShaderNodeEmission")
        e.inputs[0].default_value = col
        m.node_tree.links.new(e.outputs[0], m.node_tree.nodes["Material Output"].inputs[0])
        x, y = _city.at(u, 300.0)
        bpy.ops.mesh.primitive_cube_add(size=30, location=(x, y, 30))
        bpy.context.active_object.data.materials.append(m)


def _crop(path, out_path, preview):
    img = bpy.data.images.load(path)
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)  # bottom row first
    row0 = (90.0 + BASE_DEG) / 180.0 * h
    row1 = (90.0 + BASE_DEG + SPAN_DEG) / 180.0 * h
    out_h = H // 4 if preview else H
    out_w = w
    ys = row0 + (np.arange(out_h) + 0.5) / out_h * (row1 - row0) - 0.5
    y0 = np.clip(np.floor(ys).astype(int), 0, h - 1)
    y1 = np.clip(y0 + 1, 0, h - 1)
    f = (ys - np.floor(ys))[:, None, None]
    band = px[y0] * (1 - f) + px[y1] * f                     # bottom-up rows
    # Un-premultiplied colour under transparent pixels: haze, so mip / filter fringes stay light.
    haze = np.array(_mats.HAZE_SRGB, dtype=np.float32)  # image pixels are sRGB-encoded
    a = band[..., 3:4]
    rgb = np.where(a > 1e-4, band[..., :3], haze)
    band = np.concatenate([rgb, a], axis=2)
    # Blender's column = 0.5 - the shader's u (mirrored, half a turn): remap (markers confirm).
    cols = (w // 2 - 1 - np.arange(w)) % w
    band = band[:, cols]
    out = bpy.data.images.new("skyline", out_w, out_h, alpha=True)
    out.pixels.foreach_set(band.astype(np.float32).reshape(-1))
    out.filepath_raw = out_path
    out.file_format = "PNG"
    out.save()


def main():
    preview = os.environ.get("CARWARS_SKY_PREVIEW") == "1"
    out = _out_dir()
    os.makedirs(out, exist_ok=True)
    sc = _scene(preview)
    mats = _mats.make_all()
    _city.build(mats)
    if os.environ.get("CARWARS_SKY_MARKERS") == "1":
        _markers()
    raw = os.path.join(out, "_raw_render.png")
    sc.render.filepath = raw
    bpy.ops.render.render(write_still=True)
    final = os.path.join(out, "warsaw_skyline.png")
    _crop(raw, final, preview)
    os.remove(raw)
    print("generated " + final)


main()
