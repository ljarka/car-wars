"""Paradise Island ground and sea data (T-060, own work, CC0), numpy inside Blender's Python:
- `island_height.exr`: 193 x 193 heights in metres, one per metre (`HeightmapGround`: collision,
  terrain mesh, water depth);
- `island_mask.png`: 768 x 768 over the same square, R grass, G trail (bare sand), B occlusion;
- `island_detail.png`: tileable, R sand, G grass, B rock;
- `ocean_waves.png`: tileable patch of a wind sea (JONSWAP-like spectrum, inverse FFT),
  RG surface slope, B wave height, A foam lace.

Run via: ./scripts/build-assets.sh island_terrain
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
sys.path.insert(0, HERE)

import bpy
import numpy as np

import _shape as shape
from _blender_common import out_dir

LAYOUT = os.path.join(HERE, "..", "..", "..", "game", "arenas", "paradise_island", "layout.json")


def save(name, rgba, exr=False):
    """`rgba`: rows from north (-Z) to south, values 0..1 (or metres for the EXR)."""
    h, w = rgba.shape[:2]
    img = bpy.data.images.new(name, w, h, alpha=True, float_buffer=exr)
    img.colorspace_settings.name = "Non-Color"
    img.alpha_mode = "CHANNEL_PACKED"
    img.pixels = np.ascontiguousarray(rgba[::-1]).astype(np.float32).ravel()
    path = os.path.join(out_dir(), name)
    img.filepath_raw = path
    img.file_format = "OPEN_EXR" if exr else "PNG"
    img.save()
    print("generated " + path)


def tile_noise(n, beta, seed, stretch=(1.0, 1.0), low=1.0):
    """Tileable noise with spectrum f^-beta, normalised to mean 0, deviation 1."""
    rng = np.random.default_rng(seed)
    fx, fy = np.fft.fftfreq(n)[None, :] * n * stretch[0], np.fft.fftfreq(n)[:, None] * n * stretch[1]
    f = np.maximum(np.hypot(fx, fy), 1e-6)
    amp = np.where(f < low, 0.0, f ** -beta)
    out = np.fft.ifft2(np.fft.fft2(rng.normal(size=(n, n))) * amp).real
    return (out - out.mean()) / out.std()


def cells(n, count, seed):
    """Tileable Worley noise: distances to the nearest and the second nearest point."""
    rng = np.random.default_rng(seed)
    pts = rng.uniform(0, n, (count, 2))
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    f1 = np.full((n, n), 1e9, np.float32)
    f2 = f1.copy()
    for px, py in pts:
        dx = np.abs(xx - px)
        dy = np.abs(yy - py)
        d = np.hypot(np.minimum(dx, n - dx), np.minimum(dy, n - dy))
        f2 = np.minimum(f2, np.maximum(d, f1))
        f1 = np.minimum(f1, d)
    s = n / np.sqrt(count)
    return f1 / s, f2 / s


def height_map():
    g = np.arange(-shape.HALF, shape.HALF + 1, dtype=np.float64)
    x, z = np.meshgrid(g, g)
    h = shape.height(x, z)
    save("island_height.exr", np.dstack([h, h, h, np.ones_like(h)]), exr=True)


def blur(a, radius):
    """Gaussian blur through the FFT (the border is open sea, wrap-around does not matter)."""
    n = a.shape[0]
    f = np.fft.fftfreq(n)
    k = np.exp(-2.0 * (np.pi * radius) ** 2 * (f[None, :] ** 2 + f[:, None] ** 2))
    return np.fft.ifft2(np.fft.fft2(a) * k).real


def mask():
    n = 768
    g = ((np.arange(n) + 0.5) / n * 2.0 - 1.0) * (shape.HALF + 0.5)
    x, z = np.meshgrid(g, g)
    h = shape.height(x, z)
    grass = shape.vegetation(x, z)
    trail, shade = np.zeros((n, n)), np.zeros((n, n))
    if os.path.exists(LAYOUT):
        with open(LAYOUT, encoding="utf-8") as f:
            layout = json.load(f)
        nodes = {w["id"]: w["pos"] for w in layout["waypoints"]["nodes"]}
        for e in layout["waypoints"]["edges"]:
            a, b = np.array(nodes[e["a"]])[[0, 2]], np.array(nodes[e["b"]])[[0, 2]]
            t = np.clip(((x - a[0]) * (b - a)[0] + (z - a[1]) * (b - a)[1]) / ((b - a) @ (b - a)), 0, 1)
            d = np.hypot(x - a[0] - t * (b - a)[0], z - a[1] - t * (b - a)[1])
            trail = np.maximum(trail, 1.0 - shape.smooth(1.4, 3.6, d + 0.7 * shape.ripple(x * 3, z * 3)))
        for s in layout["scenery"]:
            r = {"palm_a": 1.9, "palm_b": 1.9, "palm_c": 1.7, "shore_rock": 2.6, "jungle_bush": 1.5,
                 "rock_arch": 2.0}.get(os.path.basename(s["scene"])[:-4])
            if r is None:
                continue
            spots = [(s["pos"][0], s["pos"][2])]
            if "rock_arch" in s["scene"]:
                w = np.radians(s["yaw_deg"])
                spots = [(s["pos"][0] + k * np.cos(w), s["pos"][2] - k * np.sin(w)) for k in (-6.2, 6.2)]
            for px, pz in spots:
                d = np.hypot(x - px, z - pz)
                shade = np.maximum(shade, 0.55 * np.exp(-(d / (r * s.get("scale", 1.0))) ** 2))
    hollow = np.clip((blur(h, 6.0) - h) * 0.55, 0.0, 0.5) * (h > shape.SEA - 0.5)
    ao = np.clip(1.0 - shade - hollow, 0.25, 1.0)
    save("island_mask.png", np.dstack([grass, trail, ao, np.ones((n, n))]))


def detail():
    n = 512
    yy, xx = np.mgrid[0:n, 0:n] / n
    warp = tile_noise(n, 1.9, 3)
    ridges = np.sin(2 * np.pi * (yy * 13 + 2 * xx) + warp * 1.7)         # wind ripples in the sand
    sand = 0.55 + 0.10 * ridges * np.clip(0.6 + 0.5 * tile_noise(n, 1.6, 4), 0, 1.4) \
        + 0.055 * tile_noise(n, 0.35, 5) + 0.05 * tile_noise(n, 1.4, 6)
    grass = np.zeros((n, n))
    for k in range(5):                                        # blades: noise stretched five ways
        a = tile_noise(n, 0.8, 20 + k, stretch=((1.0, 0.18), (0.18, 1.0), (1.0, 0.35), (0.35, 1.0),
                                               (0.6, 0.6))[k], low=14.0)
        grass = np.maximum(grass, 0.42 + 0.17 * a)
    grass = grass * (0.92 + 0.09 * tile_noise(n, 1.5, 30))
    f1, f2 = cells(n, 34, 7)
    crack = np.clip((f2 - f1) * 3.2, 0.0, 1.0)
    rock = (0.52 + 0.13 * tile_noise(n, 1.3, 8) + 0.05 * tile_noise(n, 0.5, 9)) * (0.62 + 0.38 * crack)
    save("island_detail.png", np.clip(np.dstack([sand, grass, rock, np.ones((n, n))]), 0, 1))


def waves():
    n, size = 512, 24.0                                       # metres per tile (nominal)
    k1 = np.fft.fftfreq(n, size / n) * 2 * np.pi
    kx, kz = np.meshgrid(k1, k1)
    k = np.maximum(np.hypot(kx, kz), 1e-6)
    kp = 2 * np.pi / 7.0                                      # peak wave length 7 m
    spread = np.maximum((kx * 0.8 + kz * 0.6) / k, 0.0) ** 2 * 0.85 + 0.15
    amp = np.sqrt(np.exp(-1.25 * (kp / k) ** 2) / k ** 4.3 * spread)
    amp[0, 0] = 0.0
    rng = np.random.default_rng(60)
    spec = amp * np.exp(1j * rng.uniform(0, 2 * np.pi, (n, n)))
    h = np.fft.ifft2(spec)
    scale = 1.0 / h.real.std()
    sx, sz = np.fft.ifft2(1j * kx * spec).real * scale, np.fft.ifft2(1j * kz * spec).real * scale
    # Choppy displacement gathers the surface at the crests: foam where it folds.
    dxx = np.fft.ifft2(kx * kx / k * spec).real * scale
    dzz = np.fft.ifft2(kz * kz / k * spec).real * scale
    fold = blur(np.clip((dxx + dzz) * 0.55 - 0.25, 0.0, 2.0), 1.5)
    f1, f2 = cells(n, 230, 11)
    g1, g2 = cells(n, 900, 12)
    lace = np.clip(1.0 - (f2 - f1) * 3.4, 0, 1) * 0.75 + np.clip(1.0 - (g2 - g1) * 2.6, 0, 1) * 0.45
    foam = np.clip(lace * (0.55 + 0.25 * tile_noise(n, 1.5, 13)) + fold * 0.5, 0, 1)
    slope = 1.0 / (4.0 * max(sx.std(), sz.std()))
    print("ocean_waves: slope scale %.3f" % slope)
    save("ocean_waves.png", np.clip(np.dstack([0.5 + sx * slope, 0.5 + sz * slope,
                                               0.5 + h.real * scale / 7.0, foam]), 0, 1))


height_map()
mask()
detail()
waves()
