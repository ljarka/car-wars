#!/usr/bin/env python3
"""Extract Bowling Pin 1 from EverZax's Bowling Pack GLB into a lightweight Y-up GLB
with clean [0, 1] cylindrical UVs ready for painted number textures.

Usage:
    python3 tools/assets/education_town/extract_bowling_pin.py [src_glb] [out_glb]
"""
import json
import math
import os
import struct
import sys

DEFAULT_SRC = os.path.expanduser("~/Downloads/bowling_pack_bowling_pins__ball.glb")
DEFAULT_OUT = "game/assets/bowling_pack/bowling_pin.glb"
TARGET_HEIGHT = 4.2
TARGET_BELLY_RADIUS = 0.78


def read_accessor(j, bin_data, acc_idx, fmt):
    acc = j["accessors"][acc_idx]
    bv = j["bufferViews"][acc["bufferView"]]
    off = bv.get("byteOffset", 0) + acc.get("byteOffset", 0)
    stride = bv.get("byteStride") or struct.calcsize(fmt)
    return [struct.unpack_from(fmt, bin_data, off + i * stride) for i in range(acc["count"])]


def main():
    src = sys.argv[1] if len(sys.argv) > 1 else DEFAULT_SRC
    out = sys.argv[2] if len(sys.argv) > 2 else DEFAULT_OUT

    with open(src, "rb") as f:
        magic, ver, _ = struct.unpack("<4sII", f.read(12))
        assert magic == b"glTF" and ver == 2
        clen, _ = struct.unpack("<I4s", f.read(8))
        j = json.loads(f.read(clen).decode())
        blen, _ = struct.unpack("<I4s", f.read(8))
        bin_data = f.read(blen)

    prim = j["meshes"][0]["primitives"][0]
    raw_pos = read_accessor(j, bin_data, prim["attributes"]["POSITION"], "<fff")
    raw_nrm = read_accessor(j, bin_data, prim["attributes"]["NORMAL"], "<fff")
    raw_uv = read_accessor(j, bin_data, prim["attributes"]["TEXCOORD_0"], "<ff")
    idx_acc = j["accessors"][prim["indices"]]
    idx_fmt = "<H" if idx_acc["componentType"] == 5123 else "<I"
    raw_idx = [x[0] for x in read_accessor(j, bin_data, prim["indices"], idx_fmt)]

    zs = [p[2] for p in raw_pos]
    zmin, zmax = min(zs), max(zs)
    zmid = 0.5 * (zmin + zmax)
    raw_h = zmax - zmin
    raw_r = max(math.hypot(p[0], p[1]) for p in raw_pos)

    sy = TARGET_HEIGHT / raw_h
    sxz = TARGET_BELLY_RADIUS / raw_r

    # Measure side-wall U bounds (h in 10%..90%) so seam stays exact.
    side_us = [
        raw_uv[i][0]
        for i in range(len(raw_pos))
        if 0.08 <= (raw_pos[i][2] - zmin) / raw_h <= 0.92
    ]
    umin, umax = min(side_us), max(side_us)

    out_pos = []
    out_nrm = []
    out_uv = []
    for (x, y, z), (nx, ny, nz), (u, v) in zip(raw_pos, raw_nrm, raw_uv):
        # Z-up -> Godot Y-up via -90 deg around X: (x, y, z) -> (x, z, -y)
        px = x * sxz
        py = (z - zmid) * sy
        pz = -y * sxz
        out_pos.append((px, py, pz))

        # Inverse-transpose normal transform for (sxz, sy, sxz)
        nnx = nx / sxz
        nny = nz / sy
        nnz = -ny / sxz
        nlen = math.sqrt(nnx * nnx + nny * nny + nnz * nnz) or 1.0
        out_nrm.append((nnx / nlen, nny / nlen, nnz / nlen))

        h = (z - zmin) / raw_h
        # Bottom/top flat caps have separate UV islands in original mesh; map to clean ivory corner.
        if h < 0.015 or v > 0.675 or u < umin - 0.005:
            out_uv.append((0.02, 0.98))
        else:
            un = (u - umin) / (umax - umin)
            un = max(0.0, min(1.0, un))
            # Keep U direction so painted text reads left-to-right from outside on both -Z and +Z faces.
            out_uv.append((un, 1.0 - max(0.0, min(1.0, h))))

    # Pack binary buffer (pos, nrm, uv, idx) with 4-byte alignment.
    pos_bytes = b"".join(struct.pack("<fff", *p) for p in out_pos)
    nrm_bytes = b"".join(struct.pack("<fff", *n) for n in out_nrm)
    uv_bytes = b"".join(struct.pack("<ff", *t) for t in out_uv)
    idx_bytes = b"".join(struct.pack("<H", i) for i in raw_idx)
    while len(idx_bytes) % 4 != 0:
        idx_bytes += b"\x00"

    o_pos = 0
    o_nrm = o_pos + len(pos_bytes)
    o_uv = o_nrm + len(nrm_bytes)
    o_idx = o_uv + len(uv_bytes)
    buf = pos_bytes + nrm_bytes + uv_bytes + idx_bytes

    pmin = [min(p[c] for p in out_pos) for c in range(3)]
    pmax = [max(p[c] for p in out_pos) for c in range(3)]

    gltf = {
        "asset": {"version": "2.0", "generator": "car-wars extract_bowling_pin.py"},
        "scene": 0,
        "scenes": [{"nodes": [0]}],
        "nodes": [{"name": "BowlingPin", "mesh": 0}],
        "materials": [{
            "name": "BowlingPinMat",
            "pbrMetallicRoughness": {
                "baseColorFactor": [0.97, 0.96, 0.93, 1.0],
                "metallicFactor": 0.04,
                "roughnessFactor": 0.28,
            },
        }],
        "meshes": [{
            "name": "BowlingPin",
            "primitives": [{
                "attributes": {"POSITION": 0, "NORMAL": 1, "TEXCOORD_0": 2},
                "indices": 3,
                "material": 0,
            }],
        }],
        "bufferViews": [
            {"buffer": 0, "byteOffset": o_pos, "byteLength": len(pos_bytes), "target": 34962},
            {"buffer": 0, "byteOffset": o_nrm, "byteLength": len(nrm_bytes), "target": 34962},
            {"buffer": 0, "byteOffset": o_uv, "byteLength": len(uv_bytes), "target": 34962},
            {"buffer": 0, "byteOffset": o_idx, "byteLength": len(raw_idx) * 2, "target": 34963},
        ],
        "accessors": [
            {"bufferView": 0, "componentType": 5126, "count": len(out_pos), "type": "VEC3", "min": pmin, "max": pmax},
            {"bufferView": 1, "componentType": 5126, "count": len(out_nrm), "type": "VEC3"},
            {"bufferView": 2, "componentType": 5126, "count": len(out_uv), "type": "VEC2"},
            {"bufferView": 3, "componentType": 5123, "count": len(raw_idx), "type": "SCALAR"},
        ],
        "buffers": [{"byteLength": len(buf)}],
    }

    jbytes = json.dumps(gltf, separators=(",", ":")).encode()
    while len(jbytes) % 4 != 0:
        jbytes += b" "

    os.makedirs(os.path.dirname(out), exist_ok=True)
    total = 12 + 8 + len(jbytes) + 8 + len(buf)
    with open(out, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, total))
        f.write(struct.pack("<I4s", len(jbytes), b"JSON"))
        f.write(jbytes)
        f.write(struct.pack("<I4s", len(buf), b"BIN\x00"))
        f.write(buf)
    print(f"Wrote {out}: {total} bytes, {len(out_pos)} verts, {len(raw_idx)//3} tris, bounds={pmin}..{pmax}")


if __name__ == "__main__":
    main()
