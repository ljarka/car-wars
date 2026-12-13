#!/usr/bin/env python3
"""Build the online arena library (T-056b, mirrors `build_catalog.py`) from arena source folders.

Each source folder `<src>/<id>/` holds `manifest.json`, `layout.json`, and optionally
`missions.json`, `thumb.png`, and `assets/*.glb` (folder name = manifest id). Output in `<out>/`:
  packs/<id>-v<version>.zip   zip of only the allowed data files (zero scripts)
  thumbs/<id>.png             copied from thumb.png when present
  catalog.json                {"format": 1, "packs": [...]} with relative urls, size + sha256

Usage: python3 tools/vehicle_packs/build_arena_catalog.py <src_dir> <out_dir>
"""
import hashlib
import json
import re
import shutil
import sys
import zipfile
from pathlib import Path

PACK_FORMAT = 1
ID_RE = re.compile(r"^[a-z][a-z0-9_]{1,31}$")
PALETTES = {"warsaw", "funfair", "farm", "desert", "scrapyard", "rooftop"}
PNG_SIGNATURE = b"\x89PNG\r\n\x1a\n"
ROOT_ALLOWED = {"manifest.json", "layout.json", "missions.json", "thumb.png"}
MAX_ZIP_BYTES = 64 * 1024 * 1024


def validate_folder(folder: Path) -> tuple[dict, list[Path], list[str]]:
    problems: list[str] = []
    mpath = folder / "manifest.json"
    lpath = folder / "layout.json"
    if not mpath.is_file():
        return {}, [], ["manifest.json missing"]
    if not lpath.is_file():
        return {}, [], ["layout.json missing"]
    try:
        manifest = json.loads(mpath.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        return {}, [], [f"manifest.json invalid JSON: {exc}"]
    if not isinstance(manifest, dict):
        return {}, [], ["manifest.json must be a JSON object"]
    if manifest.get("format") != PACK_FORMAT:
        problems.append(f"manifest.format must be {PACK_FORMAT}")
    pid = str(manifest.get("id", ""))
    if not ID_RE.match(pid):
        problems.append(f"manifest.id '{pid}' invalid (lowercase a-z/0-9/_, 2..32 chars)")
    elif pid != folder.name:
        problems.append(f"folder name '{folder.name}' != manifest.id '{pid}'")
    name = str(manifest.get("name", "")).strip()
    if not name or len(name) > 40:
        problems.append("manifest.name must be 1..40 chars")
    ver = manifest.get("version", 0)
    if not isinstance(ver, int) or isinstance(ver, bool) or ver < 1:
        problems.append("manifest.version must be integer >= 1")
    pal = str(manifest.get("palette", "warsaw"))
    if pal not in PALETTES:
        problems.append(f"manifest.palette '{pal}' not in {sorted(PALETTES)}")
    try:
        layout = json.loads(lpath.read_text(encoding="utf-8"))
        if not isinstance(layout, dict) or not str(layout.get("id", "")).startswith("arena:"):
            problems.append("layout.json must be a JSON object with id starting with 'arena:'")
    except (OSError, json.JSONDecodeError) as exc:
        problems.append(f"layout.json invalid JSON: {exc}")

    files: list[Path] = []
    for p in sorted(folder.rglob("*")):
        if not p.is_file() or p.name.startswith("."):
            continue
        rel = p.relative_to(folder).as_posix()
        if rel in ROOT_ALLOWED:
            if rel == "thumb.png" and p.read_bytes()[:8] != PNG_SIGNATURE:
                problems.append("thumb.png is not a valid PNG")
            files.append(p)
        elif rel.startswith("assets/") and rel.endswith(".glb") and rel.count("/") == 1:
            if p.read_bytes()[:4] != b"glTF":
                problems.append(f"{rel} is not a binary glTF")
            files.append(p)
        else:
            problems.append(f"disallowed file in arena pack: {rel}")
    return manifest, files, problems


def build_pack(folder: Path, out_dir: Path) -> tuple[dict | None, list[str]]:
    manifest, files, problems = validate_folder(folder)
    if problems:
        return None, problems
    pid = manifest["id"]
    ver = manifest["version"]
    packs_dir = out_dir / "packs"
    thumbs_dir = out_dir / "thumbs"
    packs_dir.mkdir(parents=True, exist_ok=True)
    thumbs_dir.mkdir(parents=True, exist_ok=True)
    zip_name = f"{pid}-v{ver}.zip"
    zip_path = packs_dir / zip_name
    with zipfile.ZipFile(zip_path, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        for f in files:
            rel = f.relative_to(folder).as_posix()
            info = zipfile.ZipInfo(rel, date_time=(2026, 1, 1, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            zf.writestr(info, f.read_bytes())
    raw = zip_path.read_bytes()
    if len(raw) > MAX_ZIP_BYTES:
        return None, [f"{zip_name} exceeds {MAX_ZIP_BYTES} bytes"]
    thumb_url = ""
    if (folder / "thumb.png").is_file():
        shutil.copyfile(folder / "thumb.png", thumbs_dir / f"{pid}.png")
        thumb_url = f"thumbs/{pid}.png"
    entry = {
        "id": pid,
        "name": str(manifest["name"]).strip(),
        "version": ver,
        "format": PACK_FORMAT,
        "palette": str(manifest.get("palette", "warsaw")),
        "missions_only": bool(manifest.get("missions_only", False)),
        "has_missions": (folder / "missions.json").is_file(),
        "description": str(manifest.get("description", "")).strip()[:120],
        "size_bytes": len(raw),
        "sha256": hashlib.sha256(raw).hexdigest(),
        "url": f"packs/{zip_name}",
        "thumb_url": thumb_url,
    }
    return entry, []


def build_catalog(src_dir: Path, out_dir: Path) -> int:
    out_dir.mkdir(parents=True, exist_ok=True)
    entries: list[dict] = []
    failed = False
    if src_dir.is_dir():
        for folder in sorted(p for p in src_dir.iterdir() if p.is_dir() and not p.name.startswith(".")):
            entry, problems = build_pack(folder, out_dir)
            if problems:
                failed = True
                for err in problems:
                    print(f"[arena-pack] {folder.name}: {err}", file=sys.stderr)
            elif entry is not None:
                entries.append(entry)
                print(f"[arena-pack] built {entry['id']} v{entry['version']} ({entry['size_bytes']} B)")
    if failed:
        return 1
    catalog = {"format": PACK_FORMAT, "packs": entries}
    (out_dir / "catalog.json").write_text(json.dumps(catalog, indent=2) + "\n", encoding="utf-8")
    print(f"[arena-pack] wrote {out_dir / 'catalog.json'} ({len(entries)} arena(s))")
    return 0


if __name__ == "__main__":
    if len(sys.argv) != 3:
        print("Usage: build_arena_catalog.py <src_dir> <out_dir>", file=sys.stderr)
        sys.exit(2)
    sys.exit(build_catalog(Path(sys.argv[1]), Path(sys.argv[2])))
