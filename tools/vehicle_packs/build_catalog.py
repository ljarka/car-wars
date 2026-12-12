#!/usr/bin/env python3
"""Build the online vehicle library (T-027b, ADR 0023) from pack source folders.

Each source folder `<src>/<id>/` holds `manifest.json`, `model.glb` and optionally `thumb.png`
(folder name = manifest id). Output in `<out>/`:
  packs/<id>-v<version>.zip   flat zip of exactly those files
  thumbs/<id>.png             the pack's thumb.png, else one rendered from model.glb (T-027e,
                              render_thumb.py, needs Pillow) — also put into the zip
  catalog.json                {"format": 1, "packs": [...]} with relative urls, size + sha256

The same limits as the game (`packs.*` in game/config/default_tuning.json, PackArchive caps)
are enforced; any problem fails the whole build (exit 1) so a broken pack never ships.
The game re-checks everything on install; this script only catches problems early.

Usage: python3 tools/vehicle_packs/build_catalog.py <src_dir> <out_dir>
Then upload <out_dir> and set `car_wars/vehicle_library_url` to <base>/catalog.json.
"""
import hashlib
import io
import json
import re
import struct
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TUNING = json.loads((ROOT / "game/config/default_tuning.json").read_text())
SCHEMA = json.loads((ROOT / "game/config/tuning_schema.json").read_text())
MB = 1024 * 1024
MAX_MANIFEST_BYTES = 64 * 1024
MAX_THUMB_BYTES = 1024 * 1024
PNG_SIGNATURE = b"\x89PNG\r\n\x1a\n"
PACK_FORMAT = 1
ID_RE = re.compile(r"^[a-z0-9_]{1,32}$")
ROSTER = ["prototype", "crusher", "interceptor", "bruiser", "viper"]
SPECIALS = {"spc:star_cannon", "spc:compactor", "spc:twin_plasma", "spc:bass_quake", "spc:swarm_storm"}
sys.path.insert(0, str(Path(__file__).resolve().parent))
try:
    import render_thumb
except ImportError:  # Pillow missing: packs without thumb.png get no picture
    render_thumb = None
FIELDS = sorted(k.split(".")[2] for k in SCHEMA if k.startswith("vehicles.prototype."))
CAPS_HEADER = "X-CarWars-Pack-Caps"
# Pack caps of each game release that changed them (T-052), oldest first. The server offers a game
# only the packs within the caps it sends in `X-CarWars-Pack-Caps`; a request without the header is
# a game up to 1.8.0. Add a row (and rename the last one if the release is not 1.8.1) whenever a
# release changes `packs.*`. `materials` 0 = no cap (1.8.0 had none).
GAME_CAPS = [
    ("1.8.0", {"triangles": 60000, "glb_mb": 8, "materials": 0, "texture_px": 2048, "download_mb": 16}),
    ("1.8.1", {"triangles": TUNING["packs.max_triangles"], "glb_mb": TUNING["packs.max_glb_mb"],
               "materials": TUNING["packs.max_materials"], "texture_px": TUNING["packs.max_texture_px"],
               "download_mb": TUNING["packs.max_download_mb"]}),
]


def glb_stats(data: bytes) -> tuple[int, int]:
    """(triangles, largest image side) of a binary glTF; raises ValueError when malformed."""
    if len(data) < 20 or data[:4] != b"glTF":
        raise ValueError("not a binary glTF")
    json_len = struct.unpack_from("<I", data, 12)[0]
    gltf = json.loads(data[20:20 + json_len])
    bin_start = 20 + json_len + 8
    tris = 0
    for mesh in gltf.get("meshes", []):
        for prim in mesh.get("primitives", []):
            acc_index = prim.get("indices", prim.get("attributes", {}).get("POSITION"))
            if acc_index is not None:
                tris += gltf["accessors"][acc_index]["count"] // 3
    largest = 0
    for image in gltf.get("images", []):
        if "bufferView" not in image:
            raise ValueError("external image files are not allowed")
        view = gltf["bufferViews"][image["bufferView"]]
        start = bin_start + view.get("byteOffset", 0)
        largest = max(largest, png_side(data[start:start + view["byteLength"]]))
    return tris, largest


def glb_materials(data: bytes) -> int:
    json_len = struct.unpack_from("<I", data, 12)[0]
    return max(1, len(json.loads(data[20:20 + json_len]).get("materials", [])))


def fits(entry: dict, caps: dict) -> bool:
    """Whether a catalog entry is within a game's pack caps (keys of `GAME_CAPS` rows)."""
    return (entry.get("triangles", 0) <= caps["triangles"] and entry.get("glb_bytes", 0) <= caps["glb_mb"] * MB
            and (not caps["materials"] or entry.get("materials", 0) <= caps["materials"])
            and entry.get("texture_px", 0) <= caps["texture_px"]
            and entry.get("size_bytes", 0) <= caps["download_mb"] * MB)


def min_game(entry: dict) -> str:
    """The first game version whose caps take this pack; "" when none does."""
    return next((version for version, caps in GAME_CAPS if fits(entry, caps)), "")


def parse_caps(header: str) -> dict:
    """`triangles=200000; glb_mb=14; ...` from a game; missing or malformed = the 1.8.0 caps."""
    caps = dict(GAME_CAPS[0][1])
    try:
        for part in (header or "").split(";"):
            key, _, value = part.strip().partition("=")
            if key in caps:
                caps[key] = int(value)
    except ValueError:
        return dict(GAME_CAPS[0][1])
    return caps


def filter_catalog(catalog: dict, header: str) -> dict:
    caps = parse_caps(header)
    return {**catalog, "packs": [p for p in catalog.get("packs", []) if fits(p, caps)]}


def png_side(data: bytes) -> int:
    if data[:8] == PNG_SIGNATURE:
        width, height = struct.unpack_from(">II", data, 16)
        return max(width, height)
    return 0  # JPEG etc.: the game checks decoded sizes on install


def check_physics(physics: dict) -> list[str]:
    problems = []
    for field in FIELDS:
        entry = SCHEMA[f"vehicles.prototype.{field}"]
        value = physics.get(field)
        if not isinstance(value, (int, float)) or isinstance(value, bool):
            problems.append(f"physics.{field} missing or not a number")
        elif not entry["min"] <= value <= entry["max"]:
            problems.append(f"physics.{field}={value} outside {entry['min']}..{entry['max']}")
    problems += [f"physics.{k} unknown" for k in physics if k not in FIELDS]
    return problems


def check_pack(folder: Path) -> tuple[dict, list[str]]:
    problems = []
    manifest_path = folder / "manifest.json"
    if not manifest_path.is_file() or manifest_path.stat().st_size > MAX_MANIFEST_BYTES:
        return {}, ["manifest.json missing or too big"]
    m = json.loads(manifest_path.read_text())
    if m.get("format") != PACK_FORMAT:
        problems.append(f"format must be {PACK_FORMAT}")
    if not ID_RE.match(str(m.get("id", ""))) or m.get("id") != folder.name:
        problems.append("id must be [a-z0-9_]{1,32} and equal the folder name")
    if m.get("base") not in ROSTER:
        problems.append(f"unknown base {m.get('base')}")
    if m.get("chassis") != "car":
        problems.append("chassis must be 'car'")
    if m.get("special") not in SPECIALS:
        problems.append(f"unknown special {m.get('special')}")
    elif m.get("special") == "spc:compactor" and m.get("base") != "crusher":
        problems.append("spc:compactor needs base 'crusher'")
    if m.get("model") != "model.glb":
        problems.append("model must be 'model.glb'")
    if not isinstance(m.get("version"), int) or m["version"] < 1:
        problems.append("version must be an integer >= 1")
    problems += check_physics(m.get("physics", {}))
    extra = sorted(p.name for p in folder.iterdir() if p.name not in ("manifest.json", "model.glb", "thumb.png"))
    problems += [f"unexpected file {name}" for name in extra]
    model = folder / "model.glb"
    if not model.is_file():
        return m, problems + ["model.glb missing"]
    data = model.read_bytes()
    if len(data) > TUNING["packs.max_glb_mb"] * MB:
        problems.append("model.glb too big")
    try:
        tris, side = glb_stats(data)
        if not 0 < tris <= TUNING["packs.max_triangles"]:
            problems.append(f"{tris} triangles (max {TUNING['packs.max_triangles']})")
        if side > TUNING["packs.max_texture_px"]:
            problems.append(f"texture {side}px (max {TUNING['packs.max_texture_px']})")
    except (ValueError, KeyError, IndexError, struct.error) as err:
        problems.append(f"model.glb: {err}")
    thumb = folder / "thumb.png"
    if thumb.is_file() and (thumb.stat().st_size > MAX_THUMB_BYTES or thumb.read_bytes()[:8] != PNG_SIGNATURE):
        problems.append("thumb.png must be a PNG up to 1 MB")
    return m, problems


def thumb_png(folder: Path, m: dict) -> bytes:
    """The author's thumb.png, else a render of the real model; b"" when neither is possible."""
    if (folder / "thumb.png").is_file():
        return (folder / "thumb.png").read_bytes()
    if render_thumb is None:
        print(f"warn {m['id']}: no thumb.png and Pillow is not installed - no picture")
        return b""
    try:
        img = render_thumb.render((folder / "model.glb").read_bytes(), str(m.get("model_forward", "+z")))
    except Exception as err:  # a picture must never fail the build
        print(f"warn {m['id']}: thumbnail render failed ({err})")
        return b""
    buf = io.BytesIO()
    img.save(buf, "PNG", optimize=True)
    print(f"     {m['id']}: thumbnail rendered from model.glb")
    return buf.getvalue()


def build(src: Path, out: Path) -> int:
    entries, failed = [], False
    (out / "packs").mkdir(parents=True, exist_ok=True)
    (out / "thumbs").mkdir(parents=True, exist_ok=True)
    for folder in sorted(p for p in src.iterdir() if p.is_dir()):
        m, problems = check_pack(folder)
        if problems:
            failed = True
            print(f"FAIL {folder.name}:\n  " + "\n  ".join(problems))
            continue
        zip_name = f"packs/{m['id']}-v{m['version']}.zip"
        thumb = thumb_png(folder, m)
        with zipfile.ZipFile(out / zip_name, "w", zipfile.ZIP_DEFLATED) as zf:
            for name in ("manifest.json", "model.glb"):
                zf.write(folder / name, name)
            if thumb:
                zf.writestr("thumb.png", thumb)
        blob = (out / zip_name).read_bytes()
        model = (folder / "model.glb").read_bytes()
        tris, side = glb_stats(model)
        entry = {"id": m["id"], "name": m["name"], "version": m["version"], "format": m["format"],
                 "base": m["base"], "chassis": m["chassis"], "special": m["special"],
                 "size_bytes": len(blob), "sha256": hashlib.sha256(blob).hexdigest(),
                 "url": zip_name, "thumb_url": "", "physics": m["physics"], "triangles": tris,
                 "materials": glb_materials(model), "glb_bytes": len(model), "texture_px": side}
        if thumb:
            (out / f"thumbs/{m['id']}.png").write_bytes(thumb)
            entry["thumb_url"] = f"thumbs/{m['id']}.png"
        entries.append(entry)
        print(f"ok   {m['id']} v{m['version']} ({len(blob)} bytes, games {min_game(entry) or 'none'}+)")
    if failed:
        return 1
    (out / "catalog.json").write_text(json.dumps({"format": 1, "packs": entries}, indent=2) + "\n")
    print(f"catalog.json: {len(entries)} pack(s)")
    return 0


if __name__ == "__main__":
    if len(sys.argv) != 3:
        print(__doc__)
        sys.exit(2)
    sys.exit(build(Path(sys.argv[1]), Path(sys.argv[2])))
