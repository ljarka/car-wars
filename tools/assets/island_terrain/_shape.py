"""Shape of the Paradise Island ground (T-060): one height function shared by `generate.py` (height
map, mask) and `island_kit/make_layout.py` (places every tree, pad and waypoint on the ground).
Godot axes, metres, sea level `SEA`. Point-symmetric: height(x, z) == height(-x, -z).
"""
import numpy as np

SEA = -0.55
HALF = 96                  # the height map covers -96..96 m, one sample per metre
WALL_R = 85.0              # invisible ring on the reef
PLATEAU = (9.0, 7.0)       # flat top of the lookout hill, half sizes
PLATEAU_H = 5.0
RAMP_FOOT = 33.0
POOL = (0.0, 18.5, 11.5, 7.0)          # centre x, z, radii x, z (mirrored)
MOUND = (-39.0, 27.0, 14.0, 12.0, 2.8)  # centre x, z, radii, height (mirrored)


def smooth(a, b, v):
    t = np.clip((v - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def coast_radius(x, z):
    """Distance from the centre to the waterline; even harmonics keep the point symmetry."""
    a = np.arctan2(z, x)
    return 70.0 + 2.4 * np.sin(2 * a + 0.5) + 2.7 * np.sin(4 * a + 1.9) + 1.5 * np.sin(6 * a + 0.4) \
        + 0.7 * np.sin(10 * a + 2.2)


def ripple(x, z):
    """Low, even bumps (point-symmetric), about -1..1."""
    return (np.cos(x * 0.21 + z * 0.13) + np.cos(x * 0.11 - z * 0.27) + np.cos(x * 0.37 + z * 0.31)) / 3.0


def hill(x, z):
    """Lookout hill: gentle ramps to the east and west, cliffs to the north and south."""
    ax, az = np.abs(x), np.abs(z)
    along = np.clip((RAMP_FOOT - ax) / (RAMP_FOOT - PLATEAU[0]), 0.0, 1.0)
    along = 0.5 * along + 0.5 * smooth(0.0, 1.0, along)          # rounded foot and shoulder
    width = PLATEAU[1] + 0.05 * ax + 0.5 * np.cos(x * 0.45 + 0.35 * np.sign(z)) * smooth(3.0, 9.0, ax)
    side = 1.0 - smooth(width, width + 2.6 + 0.26 * np.maximum(ax - 7.0, 0.0), az)
    return PLATEAU_H * along * side


def pool_field(x, z):
    """0 in the middle of a pool, 1 at its rim."""
    s = np.where(z >= 0, 1.0, -1.0)
    px, pz = (x * s - POOL[0]) / POOL[2], (z * s - POOL[1]) / POOL[3]
    a = np.arctan2(pz, px)
    return np.hypot(px, pz) * (1.0 + 0.06 * np.sin(3 * a + 1.0) + 0.04 * np.sin(5 * a))


def mound(x, z):
    best = 0.0
    for s in (1.0, -1.0):
        t = np.hypot((x * s - MOUND[0]) / MOUND[2], (z * s - MOUND[1]) / MOUND[3])
        best = np.maximum(best, MOUND[4] * (np.cos(np.pi * np.clip(t, 0, 1)) + 1.0) / 2.0)
    return best


def height(x, z):
    x, z = np.asarray(x, dtype=np.float64), np.asarray(z, dtype=np.float64)
    r = np.hypot(x, z)
    d = coast_radius(x, z) - r                                   # > 0 inland
    beach = SEA + (0.0 - SEA) * smooth(-2.0, 11.0, d) * 1.0
    beach = beach - 0.09 * (1.0 - smooth(-2.0, 2.5, d))
    floor = SEA - 0.09 - 0.62 * smooth(0.0, 9.0, -d)
    h = np.where(d > -2.0, beach, 0.0)
    h = np.where(d <= 0.0, np.minimum(beach, floor), h)
    reef = np.exp(-((r - 87.0) / 2.6) ** 2)
    h = h + reef * (0.42 + 0.16 * ripple(x * 2.3, z * 2.3)) * smooth(2.0, 6.0, -d)
    h = h - 9.0 * smooth(88.5, HALF, r)
    h = h + 0.05 * ripple(x, z) * smooth(4.0, 14.0, d) * smooth(70.0, 50.0, r)
    h = h + hill(x, z) + mound(x, z)
    p = pool_field(x, z)
    h = h - 1.12 * (1.0 - smooth(0.55, 1.22, p)) * (1.0 - smooth(0.6, 2.6, hill(x, z)))
    return h


def vegetation(x, z):
    """0 bare sand .. 1 grass."""
    d = coast_radius(x, z) - np.hypot(x, z)
    v = smooth(12.0, 19.0, d + 3.0 * ripple(x * 1.9, z * 1.9))
    return v * smooth(1.12, 1.5, pool_field(x, z))
