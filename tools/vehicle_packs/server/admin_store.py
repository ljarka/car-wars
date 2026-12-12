"""Vehicle library admin (T-051): the pack folders behind the `/admin` panel.

`live` = `$DATA_DIR/packs-src/<id>/` (what the catalog serves), `staging` = `$DATA_DIR/staging/<id>/`
(waiting, e.g. a pack too big for the released game). Nothing is ever erased: a deleted or
replaced pack folder moves to `$DATA_DIR/trash/<area>-<id>-v<version>-<time>/`. Checks are the
catalog build's own (`build_catalog.check_pack`), so a pack the panel publishes cannot fail the
build. Every method raises `ValueError` with a message for the owner when it refuses.
"""
import json
import shutil
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import build_catalog as bc  # noqa: E402

AREAS = {"live": "packs-src", "staging": "staging"}
FIELDS = bc.FIELDS


def _read_manifest(folder: Path) -> dict:
    try:
        return json.loads((folder / "manifest.json").read_text())
    except (OSError, ValueError):
        return {}


class Store:
    def __init__(self, data: Path):
        self.data = data
        self.trash = data / "trash"
        self.thumbs = data / ".admin-thumbs"

    def folder(self, area: str, pid: str) -> Path:
        if area not in AREAS:
            raise ValueError(f"nieznany obszar {area}")
        if not bc.ID_RE.match(pid or ""):
            raise ValueError("id: tylko a-z, 0-9 i _, do 32 znaków")
        return self.data / AREAS[area] / pid

    def packs(self) -> list[dict]:
        out = []
        for area, sub in AREAS.items():
            root = self.data / sub
            if root.is_dir():
                out += [self.info(area, p) for p in sorted(root.iterdir()) if p.is_dir()]
        return out

    def info(self, area: str, folder: Path) -> dict:
        try:
            m, problems = bc.check_pack(folder)
        except (OSError, ValueError) as err:
            m, problems = _read_manifest(folder), [f"manifest.json: {err}"]
        model = folder / "model.glb"
        tris, side, mats = 0, 0, 0
        if model.is_file():
            try:
                data = model.read_bytes()
                tris, side = bc.glb_stats(data)
                mats = bc.glb_materials(data)
            except (ValueError, KeyError, IndexError):
                pass
        size = model.stat().st_size if model.is_file() else 0
        # the zip is a little smaller than the model (deflate); the model size is the safe guess
        needs = {"triangles": tris, "materials": mats, "glb_bytes": size, "texture_px": side, "size_bytes": size}
        return {"area": area, "id": folder.name, "name": m.get("name", folder.name),
                "version": m.get("version", 0), "base": m.get("base", ""), "special": m.get("special", ""),
                "model_forward": m.get("model_forward", "+z"), "physics": m.get("physics", {}),
                "triangles": tris, "size_bytes": size, "min_game": bc.min_game(needs) if tris else "",
                "problems": problems, "mtime": int(model.stat().st_mtime) if model.is_file() else 0}

    def served(self) -> dict:
        """{id: version} of the catalog the server is serving now (public/catalog.json)."""
        try:
            packs = json.loads((self.data / "public" / "catalog.json").read_text())["packs"]
        except (OSError, ValueError, KeyError):
            return {}
        return {p["id"]: p["version"] for p in packs}

    def model_bytes(self, area: str, pid: str) -> bytes:
        model = self.folder(area, pid) / "model.glb"
        if not model.is_file():
            raise ValueError("brak model.glb")
        return model.read_bytes()

    def thumb(self, area: str, pid: str) -> bytes:
        """The pack's thumb.png, else a render of its model (cached per model file)."""
        folder = self.folder(area, pid)
        if (folder / "thumb.png").is_file():
            return (folder / "thumb.png").read_bytes()
        model = folder / "model.glb"
        if not model.is_file():
            return b""
        key = f"{area}-{pid}-{model.stat().st_mtime_ns}-{model.stat().st_size}.png"
        cached = self.thumbs / key
        if cached.is_file():
            return cached.read_bytes()
        png = bc.thumb_png(folder, _read_manifest(folder) or {"id": pid})
        if png:
            self.thumbs.mkdir(parents=True, exist_ok=True)
            for old in self.thumbs.glob(f"{area}-{pid}-*.png"):
                old.unlink()
            cached.write_bytes(png)
        return png

    def set_thumb(self, area: str, pid: str, png: bytes) -> None:
        """The panel's "use this view as the picture": `thumb.png` in the pack (catalog + game)."""
        folder = self.folder(area, pid)
        if not folder.is_dir():
            raise ValueError(f"nie ma {pid}")
        if png[:8] != bc.PNG_SIGNATURE or len(png) > bc.MAX_THUMB_BYTES:
            raise ValueError("zdjęcie musi być plikiem PNG do 1 MB")
        (folder / "thumb.png").write_bytes(png)
        for old in self.thumbs.glob(f"{area}-{pid}-*.png"):
            old.unlink()

    def _to_trash(self, area: str, folder: Path) -> None:
        version = _read_manifest(folder).get("version", 0)
        self.trash.mkdir(parents=True, exist_ok=True)
        stamp = time.strftime("%Y%m%d-%H%M%S")
        dest = self.trash / f"{area}-{folder.name}-v{version}-{stamp}"
        n = 1
        while dest.exists():
            n += 1
            dest = self.trash / f"{area}-{folder.name}-v{version}-{stamp}-{n}"
        shutil.move(str(folder), str(dest))

    def publish(self, pid: str) -> None:
        src, dst = self.folder("staging", pid), self.folder("live", pid)
        if not src.is_dir():
            raise ValueError(f"{pid} nie czeka na publikację")
        _, problems = bc.check_pack(src)
        if problems:
            raise ValueError("auto ma problemy: " + "; ".join(problems))
        if dst.is_dir():
            new, old = _read_manifest(src).get("version", 0), _read_manifest(dst).get("version", 0)
            if new <= old:
                raise ValueError(f"wersja {new} nie jest wyższa niż opublikowana {old}: gry by jej nie pobrały")
            self._to_trash("live", dst)
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.move(str(src), str(dst))

    def unpublish(self, pid: str) -> None:
        src, dst = self.folder("live", pid), self.folder("staging", pid)
        if not src.is_dir():
            raise ValueError(f"{pid} nie jest w katalogu")
        if dst.is_dir():
            raise ValueError(f"w czekających jest już {pid}: najpierw usuń tamtą wersję")
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.move(str(src), str(dst))

    def delete(self, area: str, pid: str) -> None:
        folder = self.folder(area, pid)
        if not folder.is_dir():
            raise ValueError(f"nie ma {pid}")
        self._to_trash(area, folder)

    def upload(self, pid: str, glb: bytes, name: str = "", base: str = "", special: str = "",
               forward: str = "") -> dict:
        """Puts `glb` into staging as `pid`. An existing id keeps its manifest (version + 1)."""
        dst = self.folder("staging", pid)
        if glb[:4] != b"glTF":
            raise ValueError("to nie jest plik .glb (binarny glTF)")
        if len(glb) > bc.TUNING["packs.max_glb_mb"] * bc.MB:
            raise ValueError(f"model większy niż {bc.TUNING['packs.max_glb_mb']} MB")
        known = [_read_manifest(self.folder(a, pid)) for a in AREAS if self.folder(a, pid).is_dir()]
        known = [m for m in known if m]
        if known:
            m = dict(max(known, key=lambda k: k.get("version", 0)))
            m["version"] = max(k.get("version", 0) for k in known) + 1
        else:
            if base not in bc.ROSTER:
                raise ValueError("wybierz auto bazowe")
            m = {"format": bc.PACK_FORMAT, "id": pid, "name": "", "version": 1, "base": base,
                 "chassis": "car", "special": special or "spc:bass_quake", "charges": 2,
                 "model": "model.glb", "model_forward": "+z",
                 "physics": {f: bc.TUNING[f"vehicles.{base}.{f}"] for f in FIELDS}}
        m["name"] = name.strip() or m.get("name") or pid
        if special:
            m["special"] = special
        if forward in ("+z", "-z"):
            m["model_forward"] = forward
        if dst.is_dir():
            self._to_trash("staging", dst)
        dst.mkdir(parents=True)
        (dst / "model.glb").write_bytes(glb)
        (dst / "manifest.json").write_text(json.dumps(m, indent=2, ensure_ascii=False) + "\n")
        return self.info("staging", dst)
