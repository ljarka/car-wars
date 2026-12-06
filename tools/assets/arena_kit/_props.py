"""1970s desert Americana props (look round 2). Real-world metres, Blender Z-up (+Y = Godot -Z).
Gameplay pieces keep their prefab footprints: `fence` = 40 x 3 m wall (thickness +-0.5 on Y),
`tank` = r 1.2 x 5 m pillar, `ramp_wood` = 8 m wide, rises 2.5 m over 10 m toward +Y.
"""
import math

import bmesh

import _mesh_kit as mk


def _sheet(name, mats, mat, x0, x1, z0, z1, y, ridges, depth, facing):
    """Corrugated sheet between x0..x1, zig-zag on Y around `y`, both faces."""
    bm = bmesh.new()
    cols = ridges * 2 + 1
    front, back = [], []
    for c in range(cols):
        x = x0 + (x1 - x0) * c / (cols - 1)
        dy = depth if c % 2 else 0.0
        front.append((bm.verts.new((x, y + facing * dy, z0)), bm.verts.new((x, y + facing * dy, z1))))
        back.append((bm.verts.new((x, y + facing * (dy - 0.015), z0)),
                     bm.verts.new((x, y + facing * (dy - 0.015), z1))))
    for c in range(cols - 1):
        bm.faces.new((front[c][0], front[c + 1][0], front[c + 1][1], front[c][1]))
        bm.faces.new((back[c][1], back[c + 1][1], back[c + 1][0], back[c][0]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return mk.new_object(name, bm, [mat], mats)


def fence(rnd, mats, length=40.0, height=2.9):
    parts = []
    palette = ["rust"] * 4 + ["galv"] * 3 + ["paint_teal", "paint_cream", "paint_red"]
    panel_w = 2.0
    n = int(length / panel_w)
    for side in (1.0, -1.0):
        for i in range(n):
            x0 = -length / 2 + i * panel_w - rnd.uniform(0.0, 0.08)
            x1 = x0 + panel_w + 0.1
            top = height + rnd.uniform(-0.25, 0.15)
            sheet = _sheet("sheet", mats, rnd.choice(palette), x0, x1, rnd.uniform(0.0, 0.12), top,
                           side * 0.44, 8, 0.045, side)
            sheet.rotation_euler = (side * rnd.uniform(-0.025, 0.025), 0.0, 0.0)
            parts.append(sheet)
    for i in range(n // 2 + 1):                     # timber posts and rails between the skins
        x = -length / 2 + i * 4.0
        parts.append(mk.box("post", (x, 0.0, 1.6), (0.22, 0.22, 3.2), mats, "wood", 0.03,
                            rot=(0.0, rnd.uniform(-0.03, 0.03), 0.0)))
    for z in (0.6, 2.3):
        parts.append(mk.box("rail", (0.0, 0.0, z), (length, 0.14, 0.18), mats, "wood_grey"))
    parts.append(mk.box("cap", (0.0, 0.0, height + 0.05), (length, 1.0, 0.08), mats, "galv",
                        0.02))
    return parts


def tank(rnd, mats, radius=1.2, height=4.4):
    parts = [mk.cylinder("base", (0, 0, 0.15), radius + 0.15, 0.3, mats, "concrete", "Z", 28,
                         0.03),
             mk.cylinder("shell", (0, 0, 0.3 + height / 2), radius, height, mats, "rust", "Z",
                         32)]
    for k in range(4):
        z = 0.3 + 0.2 + k * (height - 0.4) / 3
        parts.append(mk.cylinder("band", (0, 0, z), radius + 0.035, 0.08, mats, "galv", "Z", 32))
    roof = mk.lathe("roof", [(radius + 0.04, 0.0), (radius * 0.2, 0.45), (0.0, 0.5)], 32, mats,
                    "paint_cream", axis="Z", center=(0, 0, 0.3 + height))
    parts.append(roof)
    for sx in (-0.22, 0.22):                         # ladder
        parts.append(mk.tube("rail", (sx, -radius - 0.12, 0.3), (sx, -radius - 0.12, height + 0.4),
                             0.025, mats, "galv", 6))
    for k in range(int(height / 0.35)):
        z = 0.5 + k * 0.35
        parts.append(mk.tube("rung", (-0.22, -radius - 0.12, z), (0.22, -radius - 0.12, z),
                             0.018, mats, "galv", 5))
    parts.append(mk.tube("pipe", (0.0, radius * 0.8, 0.6), (0.0, radius + 0.9, 0.6), 0.09, mats,
                         "galv", 10))
    return parts


def ramp_wood(rnd, mats, length=10.0, rise=1.35, width=8.0):
    """Solid low-profile desert earth-and-rock jump mound (no hollow underside — drivable from
    every side). Front (y: 0..10) uses a gentle 7.7 deg rise (1.35 m) for controlled jumps; rear
    and flanks taper smoothly down into the ground so cars never wedge underneath."""
    import bmesh
    back_len = 6.0
    flank = 3.5
    half_w = width * 0.5
    nx, ny = 22, 18

    def height_at(x, y):
        # Longitudinal profile: linear launch 0..length, smooth rear slope length..length+back_len
        if y <= 0.0:
            hy = 0.0
        elif y <= length:
            hy = rise * (y / length)
        elif y <= length + back_len:
            t = (y - length) / back_len
            hy = rise * (0.5 * (1.0 + math.cos(math.pi * t)))
        else:
            hy = 0.0
        # Lateral profile: flat drivable deck inside |x| <= half_w, smooth natural flank outside
        ax = abs(x)
        if ax <= half_w:
            hx = 1.0
        elif ax <= half_w + flank:
            t = (ax - half_w) / flank
            hx = 0.5 * (1.0 + math.cos(math.pi * t))
        else:
            hx = 0.0
        h = hy * hx
        # Organic desert rock roughness on the flanks and back only (keep the launch deck crisp)
        if ax > half_w * 0.92 or y > length + 0.4:
            if h > 0.12:
                h += 0.12 * math.sin(x * 1.4 + y * 0.9) * math.cos(y * 1.7 - x * 0.6) * hx
        return max(-0.08, h - (0.08 if h < 0.02 else 0.0))

    bm = bmesh.new()
    xs = [-(half_w + flank) + (2.0 * (half_w + flank)) * i / nx for i in range(nx + 1)]
    ys = [-0.4 + (length + back_len + 0.8) * j / ny for j in range(ny + 1)]
    grid = []
    for y in ys:
        row = []
        for x in xs:
            row.append(bm.verts.new((x, y, height_at(x, y))))
        grid.append(row)
    for j in range(ny):
        for i in range(nx):
            bm.faces.new((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]))
    # Close bottom slightly underground so it's a watertight solid mound
    mound = mk.new_object("mound", bm, ["rock"], mats)
    mk.shade_sharp(mound, 42.0)
    parts = [mound]

    # Low wooden launch-edge marker posts with yellow hazard stripes on left/right crest edges
    for sx in (-1.0, 1.0):
        px = sx * (half_w + 0.35)
        parts.append(mk.box("post", (px, length - 0.15, rise * 0.55), (0.20, 0.20, rise * 1.1),
                            mats, "wood", 0.02))
        parts.append(mk.box("marker", (px, length - 0.15, rise + 0.18), (0.24, 0.24, 0.26),
                            mats, "paint_yellow", 0.015))
    # Embedded desert boulders along the lower flanks for visual grounding
    for (bx, by, br) in [(-5.6, 4.5, 0.55), (5.8, 6.2, 0.62), (-5.2, 11.0, 0.58), (5.4, 10.6, 0.50)]:
        boulder = mk.box("boulder", (bx, by, br * 0.35), (br * 1.6, br * 1.3, br * 0.9),
                         mats, "rock", 0.18, rot=(0.15, -0.1, rnd.uniform(0, 3.14)))
        parts.append(boulder)
    return parts


def saguaro(rnd, mats, height):
    def ribbed(name, a, b, r):
        ribs = 12
        prof = [(r * 0.0, 0.0), (r * 0.9, 0.05), (r, 0.3)]
        length = math.dist(a, b)
        prof += [(r, length - r * 0.6), (r * 0.7, length - r * 0.15), (0.0, length)]

        def bump(s, k):
            return r * 0.12 if s % 2 == 0 and 0 < k < len(prof) - 1 else 0.0
        obj = mk.lathe(name, prof, ribs * 2, mats, "cactus", axis="Z", bumps=bump)
        from mathutils import Vector
        obj.rotation_mode = "QUATERNION"
        obj.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(Vector(b) - Vector(a))
        obj.location = a
        return obj

    r = 0.32 * height / 7.0
    parts = [ribbed("trunk", (0, 0, -0.2), (0, 0, height), r)]
    for k in range(rnd.choice((1, 2, 2, 3))):
        side = 1 if k % 2 == 0 else -1
        ang = rnd.uniform(-0.6, 0.6) + (0 if side > 0 else math.pi)
        z0 = height * rnd.uniform(0.35, 0.6)
        out = rnd.uniform(0.9, 1.4)
        ox, oy = math.cos(ang) * out, math.sin(ang) * out
        parts.append(ribbed("arm_h", (0, 0, z0), (ox, oy, z0 + 0.35), r * 0.7))
        parts.append(ribbed("arm_v", (ox, oy, z0 + 0.1), (ox, oy, z0 + rnd.uniform(1.6, 2.8)),
                            r * 0.7))
    return parts


def pole_line(rnd, mats, count=5, spacing=28.0, height=9.0):
    parts = []
    tops = []
    for i in range(count):
        x = i * spacing
        lean = rnd.uniform(-0.03, 0.03)
        parts.append(mk.cylinder("pole", (x, 0, height / 2), 0.16, height, mats, "wood", "Z", 8))
        parts[-1].rotation_euler = (lean, 0.0, 0.0)
        parts.append(mk.box("arm", (x, 0, height - 0.6), (0.14, 2.4, 0.14), mats, "wood_grey"))
        for y in (-1.0, -0.35, 0.35, 1.0):
            parts.append(mk.cylinder("insul", (x, y, height - 0.45), 0.05, 0.16, mats, "glass",
                                     "Z", 6))
        tops.append(x)
    for a, b in zip(tops, tops[1:]):                  # sagging wires
        for y in (-1.0, 1.0):
            steps = 8
            pts = []
            for s in range(steps + 1):
                t = s / steps
                pts.append((a + (b - a) * t, y, height - 0.4 - 1.1 * 4 * t * (1 - t)))
            for p0, p1 in zip(pts, pts[1:]):
                parts.append(mk.tube("wire", p0, p1, 0.015, mats, "trim_black", 4))
    return parts


def weapon_crate(rnd, mats, w=1.0, d=0.7, h=0.62):
    """Military-surplus weapons crate: timber slats, steel corners and straps, amber stencil band,
    rope handles. Origin at the bottom centre."""
    parts = [mk.box("crate", (0, 0, h / 2), (w, d, h), mats, "wood", 0.02)]
    for k in range(4):                                  # slat grooves on the long faces
        z = 0.1 + k * (h - 0.16) / 3
        for sy in (1.0, -1.0):
            parts.append(mk.box("groove", (0, sy * (d / 2 + 0.002), z), (w - 0.1, 0.006, 0.012),
                                mats, "trim_black"))
    parts.append(mk.box("lid", (0, 0, h + 0.025), (w + 0.04, d + 0.04, 0.05), mats, "wood_grey",
                        0.012))
    for sx in (1.0, -1.0):
        for sy in (1.0, -1.0):
            parts.append(mk.box("corner", (sx * (w / 2 - 0.02), sy * (d / 2 - 0.02), h / 2 + 0.02),
                                (0.07, 0.07, h + 0.08), mats, "steel", 0.008))
        parts.append(mk.box("strap", (sx * w * 0.28, 0, h / 2 + 0.02), (0.06, d + 0.02, h + 0.08),
                            mats, "steel", 0.005))
        parts.append(mk.tube("handle", (sx * (w / 2 + 0.03), -0.12, h * 0.62),
                             (sx * (w / 2 + 0.03), 0.12, h * 0.62), 0.02, mats, "rope", 6))
    for sy in (1.0, -1.0):
        parts.append(mk.box("stencil", (0, sy * (d / 2 + 0.006), h * 0.55), (w * 0.34, 0.006, 0.14),
                            mats, "amber"))
    return parts


def crate_pad(rnd, mats, radius=1.55):
    """Concrete drop pad with a yellow/black hazard ring and four amber marker lamps."""
    parts = [mk.cylinder("pad", (0, 0, 0.04), radius, 0.08, mats, "concrete", "Z", 32, 0.02)]
    segs = 16
    import math as _m
    for i in range(segs):
        a = 2 * _m.pi * (i + 0.5) / segs
        r = radius - 0.18
        seg = mk.box("hazard", (r * _m.cos(a), r * _m.sin(a), 0.085),
                     (0.18, 2 * _m.pi * r / segs * 0.98, 0.01), mats,
                     "paint_yellow" if i % 2 == 0 else "trim_black", rot=(0.0, 0.0, a))
        parts.append(seg)
    for i in range(4):
        a = _m.pi / 4 + i * _m.pi / 2
        parts.append(mk.cylinder("lamp", ((radius - 0.05) * _m.cos(a), (radius - 0.05) * _m.sin(a),
                                          0.11), 0.06, 0.06, mats, "amber", "Z", 10))
    return parts


def open_container(rnd, mats):
    """Drive-through shipping container tunnel (6.2 m W x 4.6 m H x 12.0 m L; 5.4 m x 4.25 m clear)."""
    w, h, length = 6.2, 4.6, 12.0
    wall_t, roof_t = 0.36, 0.34
    parts = []
    # Side walls (left/right) + roof
    for sx in (-1.0, 1.0):
        parts.append(mk.box("wall", (sx * (w * 0.5 - wall_t * 0.5), 0.0, h * 0.5),
                            (wall_t, length, h), mats, "paint_red", 0.02))
        # Corrugated vertical ribs on outer side
        for k in range(11):
            ry = -length * 0.45 + k * (length * 0.9 / 10.0)
            parts.append(mk.box("rib", (sx * (w * 0.5 + 0.04), ry, h * 0.5),
                                (0.12, 0.32, h - 0.3), mats, "paint_red", 0.01))
        # Top and bottom steel rails
        parts.append(mk.box("rail_top", (sx * (w * 0.5 - 0.14), 0.0, h - 0.14),
                            (0.32, length + 0.08, 0.28), mats, "rim_dark", 0.01))
        parts.append(mk.box("rail_bot", (sx * (w * 0.5 - 0.14), 0.0, 0.14),
                            (0.32, length + 0.08, 0.28), mats, "rim_dark", 0.01))
    parts.append(mk.box("roof", (0.0, 0.0, h - roof_t * 0.5), (w, length, roof_t), mats, "galv", 0.02))
    # High-visibility yellow steel entry portal frames at both open ends
    for sy in (-1.0, 1.0):
        ey = sy * (length * 0.5 - 0.12)
        parts.append(mk.box("lintel", (0.0, ey, h - 0.18), (w + 0.12, 0.28, 0.36), mats, "paint_yellow", 0.01))
        for sx in (-1.0, 1.0):
            parts.append(mk.box("jamb", (sx * (w * 0.5 - 0.16), ey, h * 0.5),
                                (0.36, 0.28, h), mats, "paint_yellow", 0.01))
    return parts
