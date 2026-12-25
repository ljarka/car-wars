"""Tropical horizon panorama for Paradise Island (T-060, own work, CC0): `island_skyline.png`,
4096 x 512 RGBA, -1..44 deg (same frame as `tools/assets/skyline/`). Far volcanic islands are
ray-cast from a noise terrain (like `skyline_frost`), trade-wind cumulus towers are built from
hundreds of overlapping puffs and lit from the arena's sun (`island_palette.tres`).

Run via: ./scripts/build-assets.sh skyline_island
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

import bpy
import numpy as np

from _blender_common import out_dir

W, H = 4096, 512
BASE_DEG, SPAN_DEG = -1.0, 45.0
PX = H / SPAN_DEG                                          # pixels per degree
SUN_ELEVATION, SUN_AZIMUTH = np.radians(42.0), np.radians(140.0)
SUN = np.array([1.0, 0.95, 0.86])
SKY = np.array([0.56, 0.74, 0.95])
HAZE = np.array([0.66, 0.83, 0.94])
SEA = np.array([0.10, 0.36, 0.52])
FOREST = np.array([0.16, 0.30, 0.13])
MEADOW = np.array([0.34, 0.44, 0.18])
ROCK = np.array([0.36, 0.31, 0.27])
rng = np.random.default_rng(60)


def noise(x, y, seed):
    """Gradient noise, about -1..1."""
    xi, yi = np.floor(x).astype(np.int64), np.floor(y).astype(np.int64)
    fx, fy = (x - xi).astype(np.float32), (y - yi).astype(np.float32)
    table = np.random.default_rng(seed).uniform(0, 2 * np.pi, 65536).astype(np.float32)

    def corner(dx, dy):
        a = table[((xi + dx) * 73856093 ^ (yi + dy) * 19349663) & 65535]
        return np.cos(a) * (fx - dx) + np.sin(a) * (fy - dy)

    u, v = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a = corner(0, 0) * (1 - u) + corner(1, 0) * u
    b = corner(0, 1) * (1 - u) + corner(1, 1) * u
    return (a * (1 - v) + b * v) * 1.5


def fbm(x, y, seed, octaves=5):
    return sum(noise(x * 2.0 ** o, y * 2.0 ** o, seed + o) * 0.5 ** o for o in range(octaves))


# azimuth deg, distance m, half length m, height m
ISLANDS = ((-158, 5200, 1500, 640), (-141, 8200, 1900, 430), (-96, 9500, 2600, 720), (-38, 6400, 1100, 390),
           (-22, 11000, 3000, 900), (24, 7600, 1500, 520), (71, 10500, 2400, 560), (118, 6000, 950, 330),
           (152, 9800, 2900, 1050))


def islands(img):
    cols = np.radians(((np.arange(W) + 0.5) / W - 0.5) * 360.0)   # atan(x, z), look_sky.gdshader
    for i, (deg, far, half, top) in enumerate(ISLANDS):
        a0 = np.radians(deg)
        da = (cols - a0 + np.pi) % (2 * np.pi) - np.pi
        sel = np.nonzero(np.abs(da) < half * 1.4 / far)[0]
        r = np.linspace(far - half * 0.9, far + half * 0.9, 260)
        x, y = np.sin(da[sel])[:, None] * r, np.cos(da[sel])[:, None] * r - far
        rad = np.hypot(x / half, y / (half * 0.8)) + 0.16 * fbm(x / 900, y / 900, 70 + i)
        ridge = 1.0 - np.abs(fbm(x / 620, y / 620, 90 + i))
        h = top * np.clip(1.0 - rad, 0, 1) ** 1.25 * (0.55 + 0.62 * ridge ** 2) * 1.35 * (0.86 + 0.14 * np.clip(rad, 0, 1)) - 6.0
        hx = np.gradient(h, axis=0) / np.maximum(np.gradient(x, axis=0), 1e-3)
        hy = np.gradient(h, r, axis=1)
        n = np.sqrt(hx ** 2 + hy ** 2 + 1)
        # Local frame: x to the right seen from the arena, y away from it.
        sun_a = SUN_AZIMUTH - a0
        light = np.clip((-hx * np.sin(sun_a) * np.cos(SUN_ELEVATION) - hy * np.cos(sun_a) * np.cos(SUN_ELEVATION)
                         + np.sin(SUN_ELEVATION)) / n, 0, 1)
        steep = np.hypot(hx, hy)
        tone = fbm(x / 170, y / 170, 120 + i, 4)[..., None]
        base = FOREST * (1 + 0.45 * tone) + (MEADOW - FOREST) * np.clip(tone * 1.4 - 0.1, 0, 1)
        rock = np.clip((steep - 1.25 + tone[..., 0] * 0.4) / 0.4, 0, 1)[..., None]
        base = base + (ROCK - base) * rock
        col = base * (SUN * light[..., None] * 1.05 + SKY * 0.42)
        haze = 1 - np.exp(-far / 9500.0)
        col = np.clip(col, 0, 1) * (1 - haze) + HAZE * haze * 0.93
        elev = np.maximum.accumulate(np.degrees(np.arctan2(h, r)), axis=1)
        rows = BASE_DEG + (np.arange(int(12 * PX)) + 0.5) / PX
        for c, k in enumerate(sel):
            hit = np.searchsorted(elev[c], rows)
            seen = (hit < len(r)) & (rows > 0.0)
            img[: len(rows)][seen, k, :3] = col[c, hit[seen]]
            img[: len(rows)][seen, k, 3] = 1.0
            top_row = np.nonzero(seen)[0]
            if len(top_row) and top_row[-1] + 1 < H:                  # soft ridge line
                img[top_row[-1] + 1, k] = (*col[c, hit[top_row[-1]]], 0.45)


def cumulus(img, deg, base, width, tall, far, seed):
    """One cloud: puffs heaped into a relief, normals of the relief lit by the sun."""
    r = np.random.default_rng(seed)
    w, h = int((width * 1.5 + 6) * PX), int((tall * 1.35 + 5) * PX)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    x0, y0 = w / 2, 2.0 * PX
    relief = np.full((h, w), -1e3, np.float32)
    towers = [(r.uniform(-0.75, 0.75), r.uniform(0.45, 1.0)) for _ in range(max(2, int(width / 5)))]
    towers[0] = (r.uniform(-0.25, 0.25), 1.0)
    for _ in range(int(150 + width * 14)):
        t, power = towers[r.integers(len(towers))]
        up = r.uniform(0, 1) ** 1.3
        spread = (1.0 - 0.62 * up) * width * 0.30
        cx = x0 + (t * width * 0.36 + r.normal() * spread * 0.75) * PX
        cy = y0 + up * tall * power * PX
        rr = (0.35 + 0.95 * r.uniform() * (1 - 0.45 * up)) * (0.55 + 0.055 * width) * PX
        cz = r.normal() * rr * 0.6
        d2 = (xx - cx) ** 2 + (yy - cy) ** 2
        relief = np.maximum(relief, np.where(d2 < rr * rr, np.sqrt(np.maximum(rr * rr - d2, 0)) + cz, -1e3))
    body = relief > -500
    s = 1.0 / PX
    n = fbm(xx * s * 0.9, yy * s * 0.9, seed + 7, 6)
    fine = fbm(xx * s * 3.0, yy * s * 3.0, seed + 17, 4)
    z = np.where(body, relief, 0) + (n * 0.62 + fine * 0.10) * PX * 0.75
    for _ in range(4):
        z = (z + np.roll(z, 1, 0) + np.roll(z, -1, 0) + np.roll(z, 1, 1) + np.roll(z, -1, 1)) / 5
    gy, gx = np.gradient(z)
    ln = np.sqrt(gx ** 2 + gy ** 2 + 1)
    sa = SUN_AZIMUTH - np.radians(deg)
    lx, ly, lz = np.sin(sa) * np.cos(SUN_ELEVATION), np.sin(SUN_ELEVATION), -np.cos(sa) * np.cos(SUN_ELEVATION)
    lit = np.clip((-gx * lx - gy * ly + lz) / ln * 0.55 + 0.45, 0, 1)
    rise = np.clip((yy - y0) / (tall * PX), 0, 1)
    lit = lit * (0.42 + 0.58 * np.clip(rise * 1.8 + 0.15 + 0.25 * n, 0, 1))
    shade = np.array([0.55, 0.65, 0.78]) * 1.02
    col = shade + (np.array([1.0, 0.985, 0.95]) - shade) * np.clip(lit * 1.25, 0, 1)[..., None]
    mask = body.astype(np.float32)
    for k in (3, 5, 7):
        mask = (mask + np.roll(mask, k, 0) + np.roll(mask, -k, 0) + np.roll(mask, k, 1) + np.roll(mask, -k, 1)) / 5
    alpha = np.clip((mask + (0.26 * n + 0.16 * fine) * np.minimum(mask * 4, 1) - 0.42) * 3.0, 0, 1)
    rim = np.clip(np.cos(sa), 0, 1) * (1 - np.clip((mask - 0.5) * 2, 0, 1)) * 0.5             # silver lining
    col = np.clip(col + rim[..., None] * SUN, 0, 1)
    alpha = alpha * np.clip((yy - y0 + 0.7 * PX + n * 0.8 * PX) / (1.4 * PX), 0, 1)            # flat base
    haze = (1 - np.exp(-far)) * (1 - 0.45 * rise)
    col = col * (1 - haze[..., None]) + HAZE * haze[..., None]
    x_at = int((deg / 360.0 + 0.5) * W) - w // 2
    y_at = int((base - 2.0 - BASE_DEG) * PX)
    for row in range(h):
        y = row + y_at
        if y < int((0.12 - BASE_DEG) * PX) or y >= H:
            continue
        k = (np.arange(w) + x_at) % W
        a = alpha[row]
        old_a = img[y, k, 3]
        out_a = a + old_a * (1 - a)
        img[y, k, :3] = (col[row] * a[:, None] + img[y, k, :3] * (old_a * (1 - a))[:, None]) / np.maximum(out_a, 1e-4)[:, None]
        img[y, k, 3] = out_a


def main():
    img = np.zeros((H, W, 4), dtype=np.float32)                       # row 0 = bottom
    seed = 200
    for deg in np.arange(-180, 180, 9.0):                              # far bank low over the sea
        seed += 31
        cumulus(img, deg + rng.uniform(-4, 4), rng.uniform(1.0, 2.0), rng.uniform(6, 13), rng.uniform(0.9, 2.4), 1.15, seed)
    for deg in np.arange(-176, 180, 27.0):
        seed += 31
        cumulus(img, deg + rng.uniform(-8, 8), rng.uniform(2.2, 4.2), rng.uniform(10, 22), rng.uniform(3.0, 8.5),
                rng.uniform(0.30, 0.6), seed)
    islands(img)
    below = np.arange(H) < int((0.0 - BASE_DEG) * PX)                  # the last strip of the sea
    img[below, :, :3] = SEA
    img[below, :, 3] = 1.0
    img[..., :3] = np.clip(img[..., :3], 0, 1)
    path = os.path.join(out_dir(), "island_skyline.png")
    out = bpy.data.images.new("island_skyline", W, H, alpha=True)
    out.alpha_mode = "STRAIGHT"
    out.pixels = img.ravel()
    out.filepath_raw = path
    out.file_format = "PNG"
    out.save()
    print("generated " + path)


main()
