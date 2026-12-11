"""1970s roadside gas station (T-048), split into the pieces `DestructibleStation` swaps and tilts:
`gas_station` (forecourt, office + garage, clutter, pump islands without pumps: the pumps are
`gas_pump` props), `gas_station_glass` (windows / door, hidden when the glass breaks),
`gas_station_canopy` (roof on four posts; tilts as it burns), `gas_station_sign` (pole sign +
price board), `gas_station_canopy_fallen` (the charred deck alone, at its intact height: the game
drops it onto the forecourt when the station blows) and `gas_station_ruin` (burnt shell, buckled
posts lying low, debris). All share one local
frame: Blender Z-up, front faces -Y; office centre (5, 4), canopy centre (-4, -3), sign (-10, -7).
Original design, no real brands or text. CC0.
"""
import math

import _mesh_kit as mk

STATION_COLOURS = {
    "char": ((0.05, 0.045, 0.04), 0.0, 0.95, None, 0.0, 0.0),
    "soot": ((0.2, 0.17, 0.15), 0.0, 0.95, None, 0.0, 0.0),
    "ember": ((0.3, 0.08, 0.02), 0.0, 0.9, (1.0, 0.35, 0.08), 1.6, 0.0),
    "oil": ((0.035, 0.035, 0.04), 0.0, 0.25, None, 0.0, 0.0),
    "ice_blue": ((0.16, 0.42, 0.72), 0.0, 0.5, None, 0.0, 0.0),
    "price_dark": ((0.05, 0.05, 0.06), 0.0, 0.6, None, 0.0, 0.0),
}
BX, BY = 5.0, 4.0        # office centre
OW, OD, OH = 10.0, 6.0, 3.6
CX, CY = -4.0, -3.0      # canopy centre
SX, SY = -10.0, -7.0     # pole sign
PUMP_X = (CX - 1.6, CX + 1.6)


def _box(p, name, c, s, mats, mat, bev=0.0, rot=(0.0, 0.0, 0.0)):
    p.append(mk.box(name, c, s, mats, mat, bev, rot))


def station(rnd, mats):
    p = []
    _box(p, "slab", (0, 0, 0.05), (22.0, 16.0, 0.1), mats, "concrete", 0.05)
    for i in range(6):  # oil stains and tyre scuffs on the forecourt
        _box(p, "stain", (rnd.uniform(-9, 1), rnd.uniform(-6.5, 0.5), 0.101), (rnd.uniform(0.6, 1.6),
             rnd.uniform(0.5, 1.2), 0.004), mats, "oil", 0.0, (0, 0, rnd.uniform(0, 3.1)))
    for k in range(5):  # parking lines beside the office
        _box(p, "line", (BX - 4.0 + k * 2.6, -1.6, 0.102), (0.1, 2.6, 0.004), mats, "trim_white")
    # Office + garage.
    _box(p, "office", (BX, BY, OH / 2), (OW, OD, OH), mats, "paint_cream", 0.06)
    _box(p, "plinth", (BX, BY - OD / 2 - 0.02, 0.25), (OW + 0.1, 0.08, 0.5), mats, "paint_teal")
    _box(p, "roof", (BX, BY, OH + 0.15), (OW + 0.8, OD + 0.8, 0.3), mats, "paint_teal", 0.05)
    _box(p, "parapet", (BX, BY - OD / 2 - 0.39, OH + 0.45), (OW + 0.8, 0.12, 0.4), mats, "paint_teal")
    _box(p, "trim", (BX, BY - OD / 2 - 0.01, 3.1), (OW, 0.04, 0.35), mats, "paint_red")
    # Window and door frames (the panes are `gas_station_glass`).
    for x0, w, z0, h in ((BX - 2.6, 3.4, 0.9, 1.6), (BX - 0.2, 1.0, 0.05, 2.3)):
        y = BY - OD / 2 - 0.04
        _box(p, "frame_t", (x0, y, z0 + h + 0.04), (w + 0.16, 0.08, 0.08), mats, "trim_black")
        _box(p, "frame_b", (x0, y, z0 - 0.02), (w + 0.16, 0.1, 0.06), mats, "trim_black")
        for dx in (-w / 2 - 0.04, w / 2 + 0.04):
            _box(p, "frame_s", (x0 + dx, y, z0 + h / 2), (0.08, 0.08, h), mats, "trim_black")
    for k in (1, 2):
        _box(p, "mullion", (BX - 2.6 - 1.7 + k * 3.4 / 3, BY - OD / 2 - 0.04, 1.7), (0.05, 0.07, 1.6), mats, "trim_black")
    _box(p, "handle", (BX + 0.18, BY - OD / 2 - 0.1, 1.05), (0.04, 0.06, 0.3), mats, "chrome")
    _box(p, "garage", (BX + 2.9, BY - OD / 2 - 0.02, 1.4), (3.0, 0.06, 2.8), mats, "galv", 0.02)
    for k in range(7):
        _box(p, "garage_rib", (BX + 2.9, BY - OD / 2 - 0.06, 0.2 + k * 0.4), (3.0, 0.03, 0.04), mats, "trim_black")
    _box(p, "garage_win", (BX + 2.9, BY - OD / 2 - 0.07, 2.2), (2.4, 0.02, 0.3), mats, "glass")
    for x in (BX - 4.6, BX + 1.2):  # wall lamps
        _box(p, "lamp_arm", (x, BY - OD / 2 - 0.15, 2.9), (0.06, 0.3, 0.06), mats, "trim_black")
        _box(p, "wall_lamp", (x, BY - OD / 2 - 0.32, 2.82), (0.28, 0.16, 0.12), mats, "lamp")
    # Roof: AC unit, vent, ladder, downspouts.
    _box(p, "ac", (BX + 2.5, BY + 1.0, OH + 0.75), (1.6, 1.2, 0.9), mats, "galv", 0.03)
    p.append(mk.cylinder("ac_fan", (BX + 2.5, BY + 1.0, OH + 1.21), 0.45, 0.04, mats, "trim_black", "Z", 16))
    p.append(mk.cylinder("vent", (BX - 3.0, BY + 1.5, OH + 0.6), 0.18, 0.6, mats, "galv", "Z", 10))
    for x in (BX - OW / 2 - 0.12, BX + OW / 2 + 0.12):
        _box(p, "downspout", (x, BY - OD / 2 + 0.3, OH / 2), (0.1, 0.1, OH), mats, "paint_teal")
    for dx in (-0.25, 0.25):
        _box(p, "ladder_rail", (BX + OW / 2 + 0.15, BY + 1.5 + dx, OH / 2 + 0.3), (0.05, 0.05, OH + 0.6), mats, "galv")
    for k in range(9):
        _box(p, "ladder_rung", (BX + OW / 2 + 0.15, BY + 1.5, 0.4 + k * 0.4), (0.04, 0.5, 0.04), mats, "galv")
    # Shop front: vending machine, ice chest, newspaper box, bench, trash bins.
    vx = BX - 4.6
    _box(p, "vending", (vx, BY - OD / 2 - 0.45, 0.95), (0.9, 0.7, 1.9), mats, "paint_red", 0.04)
    _box(p, "vending_face", (vx - 0.12, BY - OD / 2 - 0.81, 1.15), (0.5, 0.02, 1.1), mats, "glass")
    _box(p, "vending_slot", (vx + 0.3, BY - OD / 2 - 0.81, 1.2), (0.12, 0.02, 0.5), mats, "lamp")
    _box(p, "ice_chest", (BX - 1.5, BY - OD / 2 - 0.5, 0.55), (1.5, 0.8, 1.1), mats, "trim_white", 0.04)
    _box(p, "ice_band", (BX - 1.5, BY - OD / 2 - 0.91, 0.75), (1.5, 0.02, 0.3), mats, "ice_blue")
    for k in range(2):
        p.append(mk.cylinder("bin", (BX + 1.0 + k * 0.7, BY - OD / 2 - 0.5, 0.45), 0.28, 0.9, mats,
                             "galv" if k else "paint_teal", "Z", 12, 0.02))
    # Air / water post at the garage corner.
    _box(p, "air_post", (BX + 5.6, BY - OD / 2 - 1.2, 0.7), (0.35, 0.3, 1.4), mats, "paint_yellow", 0.03)
    p.append(mk.tube("air_hose", (BX + 5.6, BY - OD / 2 - 1.37, 1.1), (BX + 5.2, BY - OD / 2 - 1.6, 0.15), 0.025,
                     mats, "trim_black", 6))
    # Pump islands with kerbs and crash bollards (the pumps themselves are props).
    for x in PUMP_X:
        _box(p, "island", (x, CY, 0.1), (1.0, 2.8, 0.2), mats, "concrete", 0.03)
        _box(p, "island_kerb", (x, CY, 0.205), (1.04, 2.84, 0.01), mats, "paint_yellow")
        for dy in (-1.6, 1.6):
            p.append(mk.cylinder("bollard", (x, CY + dy, 0.55), 0.09, 0.9, mats, "paint_yellow", "Z", 10))
        _box(p, "cabinet", (x, CY + 1.1, 0.5), (0.5, 0.35, 0.6), mats, "galv", 0.02)
    # Clutter: oil drums, tyre stacks, crates, propane cage.
    for i in range(5):
        a = rnd.uniform(0, 2 * math.pi)
        p.append(mk.cylinder("drum", (BX + 4.5 + math.cos(a) * 0.9, BY + 3.6 + math.sin(a) * 0.6, 0.45), 0.3, 0.9,
                             mats, rnd.choice(["rust", "paint_red", "paint_teal"]), "Z", 12, 0.02))
    for sx0, n in ((BX - 5.5, 4), (BX - 6.4, 3)):
        for k in range(n):
            p.append(mk.lathe("tyre", [(0.22, -0.12), (0.36, -0.12), (0.38, 0.0), (0.36, 0.12), (0.22, 0.12)], 14,
                              mats, "rubber", axis="Z", center=(sx0, BY + 3.6, 0.13 + k * 0.25)))
    for k in range(3):
        _box(p, "crate", (BX - 3.0 + k * 0.9, BY + 3.7, 0.35 + (0.7 if k == 1 else 0)), (0.8, 0.8, 0.7), mats, "wood",
             0.02)
    _box(p, "cage", (BX + 0.8, BY + 3.75, 0.8), (1.6, 0.7, 1.6), mats, "galv", 0.0)
    for k in range(4):
        p.append(mk.cylinder("propane", (BX + 0.25 + k * 0.37, BY + 3.75, 0.55), 0.15, 1.0, mats, "trim_white", "Z",
                             10))
    return p


def glass(_rnd, mats):
    y = BY - OD / 2 - 0.03
    return [mk.box("window", (BX - 2.6, y, 1.7), (3.4, 0.03, 1.6), mats, "glass"),
            mk.box("door", (BX - 0.2, y, 1.2), (1.0, 0.03, 2.3), mats, "glass")]


def canopy(_rnd, mats):
    """Canopy roof on four posts, built around its own base (posts stand at z = 0)."""
    p = []
    for px in (CX - 3.5, CX + 3.5):
        for py in (CY - 2.0, CY + 2.0):
            _box(p, "post", (px, py, 2.4), (0.3, 0.3, 4.8), mats, "paint_cream", 0.03)
            _box(p, "post_guard", (px, py, 0.5), (0.42, 0.42, 1.0), mats, "paint_yellow", 0.03)
    _box(p, "deck", (CX, CY, 5.0), (10.0, 6.5, 0.45), mats, "paint_teal", 0.06)
    for dy in (-3.26, 3.26):
        _box(p, "fascia", (CX, CY + dy, 5.0), (10.0, 0.04, 0.3), mats, "paint_red")
        _box(p, "fascia_w", (CX, CY + dy * 1.003, 4.83), (10.0, 0.03, 0.06), mats, "trim_white")
    for dx in (-5.01, 5.01):
        _box(p, "fascia_s", (CX + dx, CY, 5.0), (0.04, 6.5, 0.3), mats, "paint_red")
    for ix in range(4):
        for iy in range(2):
            _box(p, "light", (CX - 3.6 + ix * 2.4, CY - 1.3 + iy * 2.6, 4.76), (1.6, 0.5, 0.03), mats, "lamp")
    return p


def sign(_rnd, mats):
    p = [mk.cylinder("sign_post", (SX, SY, 4.5), 0.18, 9.0, mats, "galv", "Z", 10),
         mk.cylinder("sign_disc", (SX, SY, 9.6), 1.6, 0.25, mats, "paint_cream", "Y", 32, 0.03),
         mk.cylinder("sign_ring", (SX, SY - 0.14, 9.6), 1.35, 0.04, mats, "paint_red", "Y", 32),
         mk.cylinder("sign_core", (SX, SY - 0.17, 9.6), 0.9, 0.04, mats, "paint_teal", "Y", 32),
         mk.box("sign_bar", (SX, SY - 0.2, 9.6), (3.4, 0.04, 0.42), mats, "neon")]
    # Price board under the disc: three rows of amber "digits" (bars, no text).
    p.append(mk.box("price_board", (SX, SY - 0.05, 6.6), (2.2, 0.16, 1.5), mats, "price_dark", 0.02))
    p.append(mk.box("price_frame", (SX, SY - 0.05, 7.4), (2.3, 0.2, 0.1), mats, "paint_red"))
    for row in range(3):
        for k in range(3):
            p.append(mk.box("digit", (SX - 0.1 + k * 0.42, SY - 0.14, 7.05 - row * 0.45), (0.3, 0.02, 0.26),
                            mats, "amber"))
        p.append(mk.box("grade", (SX - 0.75, SY - 0.14, 7.05 - row * 0.45), (0.4, 0.02, 0.2),
                        mats, ("paint_red", "paint_teal", "paint_yellow")[row]))
    return p


def canopy_fallen(rnd, mats):
    """Charred canopy deck at its intact height (z = 5); `StationVisual` drops it to the ground."""
    p = []
    _box(p, "deck", (CX, CY, 5.0), (9.8, 6.4, 0.4), mats, "char", 0.04)
    for dy in (-3.22, 3.22):
        _box(p, "fascia", (CX + rnd.uniform(-0.3, 0.3), CY + dy, 5.0), (9.2, 0.05, 0.3), mats, "soot")
    for _ in range(6):
        _box(p, "panel_hole", (CX + rnd.uniform(-4, 4), CY + rnd.uniform(-2.6, 2.6), 4.79), (rnd.uniform(0.6, 1.6),
             rnd.uniform(0.4, 0.9), 0.02), mats, "ember" if rnd.random() < 0.3 else "trim_black")
    return p


def ruin(rnd, mats):
    """Burnt shell: broken office walls, fallen roof, collapsed canopy, scattered debris."""
    p = []
    _box(p, "slab", (0, 0, 0.05), (22.0, 16.0, 0.1), mats, "soot", 0.05)
    for x in PUMP_X:
        _box(p, "island", (x, CY, 0.1), (1.0, 2.8, 0.2), mats, "char", 0.03)
    # Office walls: jagged, uneven heights, charred.
    for side, (cx, cy, sx, sy) in enumerate(((BX, BY - OD / 2 + 0.15, OW, 0.3), (BX, BY + OD / 2 - 0.15, OW, 0.3),
                                             (BX - OW / 2 + 0.15, BY, 0.3, OD), (BX + OW / 2 - 0.15, BY, 0.3, OD))):
        n = 6 if sx > sy else 4
        for k in range(n):
            t = (k + 0.5) / n - 0.5
            h = rnd.uniform(0.8, 2.6) if side != 1 else rnd.uniform(1.8, 3.2)
            c = (cx + t * sx, cy, h / 2) if sx > sy else (cx, cy + t * sy, h / 2)
            s = (sx / n + 0.05, sy, h) if sx > sy else (sx, sy / n + 0.05, h)
            _box(p, "wall", c, s, mats, rnd.choice(["char", "soot", "soot"]), 0.02)
    _box(p, "roof_fallen", (BX + 0.5, BY + 0.5, 1.1), (OW - 1.0, OD - 1.0, 0.25), mats, "char", 0.02,
         (0.16, -0.12, 0.05))
    # Canopy posts buckled at the base and lying low (the deck itself is `canopy_fallen`, on top).
    for px, py, dx in ((CX - 3.5, CY - 2.0, -1), (CX - 3.5, CY + 2.0, -1), (CX + 3.5, CY - 2.0, 1),
                       (CX + 3.5, CY + 2.0, 1)):
        knee = (px + dx * 0.25, py, 0.55)
        p.append(mk.tube("post_stub", (px, py, 0.0), knee, 0.15, mats, "soot", 6))
        p.append(mk.tube("post_bent", knee, (px + dx * 2.6, py + rnd.uniform(-0.6, 0.6), 0.25), 0.15, mats, "soot", 6))
    # Fallen sign post and disc.
    p.append(mk.tube("sign_post", (SX, SY, 0.0), (SX + 7.5, SY + 2.5, 0.3), 0.18, mats, "soot", 8))
    p.append(mk.cylinder("sign_disc", (SX + 8.2, SY + 2.9, 0.35), 1.6, 0.25, mats, "char", "Z", 24))
    # Debris and glowing embers.
    for _ in range(28):
        c = (rnd.uniform(-10, 10), rnd.uniform(-7, 7), 0.15)
        _box(p, "debris", c, (rnd.uniform(0.3, 1.4), rnd.uniform(0.2, 0.9), rnd.uniform(0.08, 0.3)), mats,
             rnd.choice(["char", "soot", "rust", "galv"]), 0.0, (rnd.uniform(-0.3, 0.3), rnd.uniform(-0.3, 0.3),
                                                                 rnd.uniform(0, 3.1)))
    for _ in range(10):
        _box(p, "ember", (BX + rnd.uniform(-4, 4), BY + rnd.uniform(-2.5, 2.5), 0.12), (rnd.uniform(0.3, 0.8),
             rnd.uniform(0.2, 0.5), 0.06), mats, "ember", 0.0, (0, 0, rnd.uniform(0, 3.1)))
    for i in range(4):
        p.append(mk.cylinder("drum_burnt", (BX + 4.5 + i * 0.7, BY + 3.3 + (i % 2) * 0.6, 0.3), 0.3, 0.6 + (i % 2) * 0.3,
                             mats, "char", "Z", 10))
    return p
