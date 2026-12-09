#!/usr/bin/env python3
"""Render a vehicle pack's model.glb to a thumbnail PNG (T-027e) — no GPU, Pillow only.

Binary glTF: meshes under the scene's node hierarchy (TRS or matrix), triangle primitives,
base colour = material baseColorFactor x embedded texture (PNG/JPEG) sampled at each triangle's
UV centre, plus emissive. Flat Lambert lighting (key + fill), painter's algorithm (far to near),
2x supersampling, soft ground shadow, transparent background. 3/4 view from the front-left,
nose along +Z (or -Z with forward="-z", like the manifest's `model_forward`).

Usage: python3 render_thumb.py model.glb thumb.png [+z|-z]
"""
import io
import json
import math
import struct
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

WIDTH, HEIGHT, SUPERSAMPLE = 320, 200, 2
MARGIN = 0.08            # of the picture, around the model
KEY = (-0.45, 0.8, 0.4)  # light directions (towards the light), model space
FILL = (0.6, 0.35, -0.5)
AMBIENT, KEY_GAIN, FILL_GAIN = 0.38, 0.72, 0.22
CAM_DIR = (-0.62, 0.42, 0.66)  # from the model towards the camera: front-left, above
FOV_DIST = 3.2                 # camera distance in model radii (mild perspective)
COMPONENTS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
FORMATS = {5120: "b", 5121: "B", 5122: "h", 5123: "H", 5125: "I", 5126: "f"}
NORMALIZE = {5120: 127.0, 5121: 255.0, 5122: 32767.0, 5123: 65535.0}


def norm(v):
    length = math.sqrt(sum(c * c for c in v)) or 1.0
    return tuple(c / length for c in v)


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def mat_mul(a, b):  # 4x4 column-major
    return [sum(a[k * 4 + r] * b[c * 4 + k] for k in range(4)) for c in range(4) for r in range(4)]


def node_matrix(node):
    if "matrix" in node:
        return list(node["matrix"])
    tx, ty, tz = node.get("translation", (0, 0, 0))
    x, y, z, w = node.get("rotation", (0, 0, 0, 1))
    sx, sy, sz = node.get("scale", (1, 1, 1))
    rot = [1 - 2 * (y * y + z * z), 2 * (x * y + z * w), 2 * (x * z - y * w), 0,
           2 * (x * y - z * w), 1 - 2 * (x * x + z * z), 2 * (y * z + x * w), 0,
           2 * (x * z + y * w), 2 * (y * z - x * w), 1 - 2 * (x * x + y * y), 0,
           0, 0, 0, 1]
    scale = [sx, 0, 0, 0, 0, sy, 0, 0, 0, 0, sz, 0, 0, 0, 0, 1]
    m = mat_mul(rot, scale)
    m[12], m[13], m[14] = tx, ty, tz
    return m


def transform(m, p):
    return (m[0] * p[0] + m[4] * p[1] + m[8] * p[2] + m[12],
            m[1] * p[0] + m[5] * p[1] + m[9] * p[2] + m[13],
            m[2] * p[0] + m[6] * p[1] + m[10] * p[2] + m[14])


class Glb:
    def __init__(self, data: bytes):
        if data[:4] != b"glTF":
            raise ValueError("not a binary glTF")
        json_len = struct.unpack_from("<I", data, 12)[0]
        self.gltf = json.loads(data[20:20 + json_len])
        self.bin = data[20 + json_len + 8:]
        self._images = {}

    def accessor(self, index):
        acc = self.gltf["accessors"][index]
        view = self.gltf["bufferViews"][acc["bufferView"]]
        comps = COMPONENTS[acc["type"]]
        fmt = FORMATS[acc["componentType"]]
        size = struct.calcsize("<" + fmt)
        stride = view.get("byteStride") or size * comps
        start = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
        scale = NORMALIZE.get(acc["componentType"]) if acc.get("normalized") else None
        out = []
        for i in range(acc["count"]):
            vals = struct.unpack_from("<" + fmt * comps, self.bin, start + i * stride)
            out.append(tuple(v / scale for v in vals) if scale else vals)
        return out

    def image(self, texture_index):
        if texture_index not in self._images:
            src = self.gltf["textures"][texture_index].get("source")
            img = None
            if src is not None and "bufferView" in self.gltf["images"][src]:
                view = self.gltf["bufferViews"][self.gltf["images"][src]["bufferView"]]
                start = view.get("byteOffset", 0)
                img = Image.open(io.BytesIO(self.bin[start:start + view["byteLength"]])).convert("RGBA")
            self._images[texture_index] = img
        return self._images[texture_index]

    def material(self, index):
        if index is None:
            return (0.8, 0.8, 0.8, 1.0), None, (0.0, 0.0, 0.0)
        mat = self.gltf["materials"][index]
        pbr = mat.get("pbrMetallicRoughness", {})
        tex = pbr.get("baseColorTexture", {}).get("index")
        return tuple(pbr.get("baseColorFactor", (1, 1, 1, 1))), tex, tuple(mat.get("emissiveFactor", (0, 0, 0)))

    def triangles(self):
        """[(p0, p1, p2, rgba, emissive)] in model space."""
        tris = []
        scene = self.gltf.get("scenes", [{}])[self.gltf.get("scene", 0)]
        roots = scene.get("nodes", range(len(self.gltf.get("nodes", []))))
        stack = [(i, [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]) for i in roots]
        while stack:
            idx, parent = stack.pop()
            node = self.gltf["nodes"][idx]
            world = mat_mul(parent, node_matrix(node))
            stack += [(c, world) for c in node.get("children", [])]
            if "mesh" in node:
                for prim in self.gltf["meshes"][node["mesh"]]["primitives"]:
                    if prim.get("mode", 4) == 4:
                        tris += self._primitive(prim, world)
        return tris

    def _primitive(self, prim, world):
        pos = [transform(world, p) for p in self.accessor(prim["attributes"]["POSITION"])]
        uvs = self.accessor(prim["attributes"]["TEXCOORD_0"]) if "TEXCOORD_0" in prim["attributes"] else None
        idx = [i[0] for i in self.accessor(prim["indices"])] if "indices" in prim else list(range(len(pos)))
        factor, tex, emissive = self.material(prim.get("material"))
        img = self.image(tex) if tex is not None else None
        out = []
        for t in range(0, len(idx) - 2, 3):
            a, b, c = idx[t], idx[t + 1], idx[t + 2]
            color = factor
            if img is not None and uvs is not None:
                u = (uvs[a][0] + uvs[b][0] + uvs[c][0]) / 3.0
                v = (uvs[a][1] + uvs[b][1] + uvs[c][1]) / 3.0
                px = img.getpixel((int(u % 1.0 * img.width) % img.width, int(v % 1.0 * img.height) % img.height))
                color = tuple(factor[i] * px[i] / 255.0 for i in range(4))
            out.append((pos[a], pos[b], pos[c], color, emissive))
        return out


def srgb(linear):
    return int(255 * max(0.0, min(1.0, linear)) ** (1 / 2.2) + 0.5)


def render(glb_bytes: bytes, forward: str = "+z") -> Image.Image:
    tris = Glb(glb_bytes).triangles()
    if not tris:
        raise ValueError("model has no triangles")
    flip = -1.0 if forward == "-z" else 1.0
    if flip < 0:  # turn the model so its nose points along +Z
        tris = [tuple((-p[0], p[1], -p[2]) for p in t[:3]) + t[3:] for t in tris]
    pts = [p for t in tris for p in t[:3]]
    lo = [min(p[i] for p in pts) for i in range(3)]
    hi = [max(p[i] for p in pts) for i in range(3)]
    center = tuple((lo[i] + hi[i]) / 2 for i in range(3))
    radius = max(math.dist(center, p) for p in pts) or 1.0
    back = norm(CAM_DIR)
    right = norm(cross((0.0, 1.0, 0.0), back))
    up = cross(back, right)
    eye = tuple(center[i] + back[i] * radius * FOV_DIST for i in range(3))
    key, fill = norm(KEY), norm(FILL)

    def project(p):
        d = sub(p, eye)
        z = -dot(d, back)
        return dot(d, right) / z, -dot(d, up) / z, z

    shaded = []
    for p0, p1, p2, color, emissive in tris:
        n = norm(cross(sub(p1, p0), sub(p2, p0)))
        centroid = tuple((p0[i] + p1[i] + p2[i]) / 3 for i in range(3))
        if dot(n, sub(eye, centroid)) < 0:
            n = (-n[0], -n[1], -n[2])
        light = AMBIENT + KEY_GAIN * max(0.0, dot(n, key)) + FILL_GAIN * max(0.0, dot(n, fill))
        rgb = tuple(srgb(color[i] * light + emissive[i]) for i in range(3))
        q = [project(p) for p in (p0, p1, p2)]
        shaded.append((sum(v[2] for v in q) / 3, q, rgb))
    shadow_pts = [project((x, lo[1], z)) for x in (lo[0], hi[0]) for z in (lo[2], hi[2])]
    xs = [v[0] for _, q, _ in shaded for v in q] + [v[0] for v in shadow_pts]
    ys = [v[1] for _, q, _ in shaded for v in q] + [v[1] for v in shadow_pts]
    w, h = WIDTH * SUPERSAMPLE, HEIGHT * SUPERSAMPLE
    span_x, span_y = max(xs) - min(xs) or 1.0, max(ys) - min(ys) or 1.0
    scale = min(w * (1 - 2 * MARGIN) / span_x, h * (1 - 2 * MARGIN) / span_y)
    ox = w / 2 - (min(xs) + max(xs)) / 2 * scale
    oy = h / 2 - (min(ys) + max(ys)) / 2 * scale

    def screen(v):
        return (ox + v[0] * scale, oy + v[1] * scale)

    shadow = Image.new("L", (w, h), 0)
    ImageDraw.Draw(shadow).polygon([screen(shadow_pts[i]) for i in (0, 1, 3, 2)], fill=150)
    shadow = shadow.filter(ImageFilter.GaussianBlur(w * 0.02))
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    img.putalpha(shadow)
    draw = ImageDraw.Draw(img)
    for _, q, rgb in sorted(shaded, key=lambda s: -s[0]):
        poly = [screen(v) for v in q]
        draw.polygon(poly, fill=rgb + (255,), outline=rgb + (255,))
    return img.resize((WIDTH, HEIGHT), Image.LANCZOS)


def render_file(glb: Path, out: Path, forward: str = "+z") -> None:
    render(glb.read_bytes(), forward).save(out, "PNG", optimize=True)


if __name__ == "__main__":
    if len(sys.argv) not in (3, 4):
        print(__doc__)
        sys.exit(2)
    render_file(Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3] if len(sys.argv) == 4 else "+z")
