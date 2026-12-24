"""Alpine horizon panorama for Frost Pass (T-057, own work, CC0): `frost_skyline.png`, 4096 x 512
RGBA, -1..44 deg (same frame as `tools/assets/skyline/`). Not painted: a ridged-noise mountain
terrain around the arena is ray-cast column by column (numpy, runs in Blender's Python), lit from
the arena's sun (`frost_palette.tres` elevation / azimuth), with rock on steep faces, spruce forest
low down and distance haze.

Run via: ./scripts/build-assets.sh skyline_frost
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

import bpy
import numpy as np

from _blender_common import out_dir

W, H, SS = 4096, 512, 2
BASE_DEG, SPAN_DEG = -1.0, 45.0
SUN_ELEVATION, SUN_AZIMUTH = np.radians(32.0), np.radians(40.0)
RADII = np.geomspace(1300.0, 15000.0, 900).astype(np.float32)
SEED = 57

SNOW = np.array([0.95, 0.96, 0.98])
ROCK = np.array([0.37, 0.36, 0.39])
FOREST = np.array([0.20, 0.29, 0.30])
SUN = np.array([1.0, 0.95, 0.86])
SKY = np.array([0.50, 0.66, 0.92])
HAZE = np.array([0.72, 0.83, 0.95])


def noise(x, y, seed):
    """Gradient noise, about -1..1."""
    xi, yi = np.floor(x).astype(np.int64), np.floor(y).astype(np.int64)
    fx, fy = (x - xi).astype(np.float32), (y - yi).astype(np.float32)
    table = np.random.default_rng(seed).uniform(0, 2 * np.pi, 65536).astype(np.float32)

    def corner(dx, dy):
        a = table[((xi + dx) * 73856093 ^ (yi + dy) * 19349663) & 65535]
        return np.cos(a) * (fx - dx) + np.sin(a) * (fy - dy)

    u, v = fx * fx * fx * (fx * (fx * 6 - 15) + 10), fy * fy * fy * (fy * (fy * 6 - 15) + 10)
    a = corner(0, 0) * (1 - u) + corner(1, 0) * u
    b = corner(0, 1) * (1 - u) + corner(1, 1) * u
    return (a * (1 - v) + b * v) * 1.5


def terrain(x, y):
    wx = x + 500.0 * noise(x / 2600.0, y / 2600.0, SEED + 1)
    wy = y + 500.0 * noise(x / 2600.0, y / 2600.0, SEED + 2)
    total, weight, amp = 0.0, 1.0, 1.0
    for o in range(8):                                     # ridged multifractal
        n = 1.0 - np.abs(noise(wx * 2.0 ** o / 3600.0, wy * 2.0 ** o / 3600.0, SEED + 10 + o))
        n = n * n * weight
        weight = np.clip(n * 1.7, 0.0, 1.0)
        total = total + n * amp
        amp *= 0.47
    return total / 1.75


def main():
    path = os.path.join(out_dir(), "frost_skyline.png")
    cols = W * SS
    # u = atan2(x, z) / TAU + 0.5 (look_sky.gdshader)
    az = ((np.arange(cols) + 0.5) / cols - 0.5) * 2 * np.pi
    az = az.astype(np.float32)[:, None]
    x, z = np.sin(az) * RADII, np.cos(az) * RADII
    rise = np.clip((RADII - 900.0) / 5200.0, 0.0, 1.0)
    rise = rise * rise * (3 - 2 * rise)
    h = terrain(x, z) ** 1.2 * (110.0 + 2550.0 * rise) - 60.0
    slope_r = np.gradient(h, RADII, axis=1)
    slope_a = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / (4 * np.pi / cols * RADII)
    nx = -(slope_r * np.sin(az) + slope_a * np.cos(az))
    nz = -(slope_r * np.cos(az) - slope_a * np.sin(az))
    length = np.sqrt(nx * nx + nz * nz + 1.0)
    steep = np.hypot(slope_r, slope_a)
    sun = (np.cos(SUN_ELEVATION) * np.sin(SUN_AZIMUTH), np.sin(SUN_ELEVATION),
           np.cos(SUN_ELEVATION) * np.cos(SUN_AZIMUTH))
    light = np.clip((nx * sun[0] + sun[1] + nz * sun[2]) / length, 0.0, 1.0)
    grain = noise(x / 140.0, z / 140.0, SEED + 40)
    rock = np.clip((steep + grain * 0.55 - 1.6) / 0.6, 0.0, 1.0) * 0.85
    trees = noise(x / 160.0, z / 160.0, SEED + 41)
    forest = np.clip((430.0 + grain * 160.0 - h) / 160.0, 0, 1) * np.clip(1.5 - steep, 0, 1)
    forest = forest * np.clip(0.42 + trees * 0.5, 0.0, 0.62)
    base = SNOW + (ROCK - SNOW) * rock[..., None]
    base = base + (FOREST - base) * forest[..., None]
    col = base * (SUN * light[..., None] * 0.82 + SKY * (0.62 + 0.18 / length)[..., None])
    haze = 1.0 - np.exp(-RADII / 17000.0)
    col = np.clip(col, 0, 1) * (1 - haze[:, None]) + HAZE * haze[:, None]

    col[:, 0] = SNOW * (SUN * 0.45 + SKY * 0.72)                 # snowfield in front of the terrain
    horizon = np.maximum.accumulate(np.degrees(np.arctan2(h, RADII)), axis=1)
    rows = H * SS
    elev = BASE_DEG + (np.arange(rows) + 0.5) / rows * SPAN_DEG          # bottom to top
    img = np.zeros((rows, cols, 4), dtype=np.float32)
    for c in range(cols):
        hit = np.searchsorted(horizon[c], elev)
        seen = hit < len(RADII)
        img[seen, c, :3] = col[c, hit[seen]]
        img[seen, c, 3] = 1.0
    img[..., :3] *= img[..., 3:]
    img = img.reshape(H, SS, W, SS, 4).mean(axis=(1, 3))
    img[..., :3] /= np.maximum(img[..., 3:], 1e-4)
    print("top row used: %d / %d" % (np.nonzero(img[..., 3].max(axis=1))[0].max(), H))
    out = bpy.data.images.new("frost_skyline", W, H, alpha=True)
    out.alpha_mode = "STRAIGHT"
    out.pixels = img.ravel()
    out.filepath_raw = path
    out.file_format = "PNG"
    out.save()
    print("generated " + path)


main()
