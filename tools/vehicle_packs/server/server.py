#!/usr/bin/env python3
"""Car Wars vehicle library server (T-027d follow-up, ADR 0023).

Serves the catalog built from `$DATA_DIR/packs-src/<id>/` (manifest.json + model.glb + thumb.png)
into `$DATA_DIR/public/` (catalog.json, packs/*.zip, thumbs/*.png). The catalog is rebuilt with
`tools/vehicle_packs/build_catalog.py` at start and whenever `packs-src/` changes (checked on each
catalog request); a failed build keeps the last good catalog and logs the problems.

With `CARWARS_API_KEY` set, every request needs `X-API-Key: <key>` or
`Authorization: Bearer <key>` (the game sends both), otherwise 401. GET/HEAD only, only the
three file kinds above, no directory listing. `/` and `/catalog` are aliases of `/catalog.json`
(the game turns a bare `ip:port` into `.../catalog.json` anyway).

`/catalog.json` lists only the packs within the requesting game's caps (T-052,
`X-CarWars-Pack-Caps`; no header = a game up to 1.8.0, see `build_catalog.GAME_CAPS`).

`/admin` is the owner's panel (T-051, `admin.py`): its own key, `CARWARS_ADMIN_KEY` (empty = off).

Env: CARWARS_API_KEY (empty = open), CARWARS_ADMIN_KEY, DATA_DIR (default /data), PORT (default 8765).
"""
import hmac
import json
import os
import re
import shutil
import subprocess
import sys
import threading
from datetime import datetime
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

import admin
from admin_store import Store, bc

HERE = Path(__file__).resolve().parent
BUILD_SCRIPT = HERE.parent / "build_catalog.py"
ARENA_BUILD_SCRIPT = HERE.parent / "build_arena_catalog.py"
DATA = Path(os.environ.get("DATA_DIR", "/data"))
SRC = DATA / "packs-src"
PUBLIC = DATA / "public"
ARENAS_SRC = DATA / "arenas-src"
ARENAS_PUBLIC = DATA / "public-arenas"
API_KEY = os.environ.get("CARWARS_API_KEY", "").strip()
PORT = int(os.environ.get("PORT", "8765"))
STORE = Store(DATA)
ALLOWED = [
    (re.compile(r"^/catalog\.json$"), "application/json"),
    (re.compile(r"^/packs/[a-z0-9_]{1,32}-v\d+\.zip$"), "application/zip"),
    (re.compile(r"^/thumbs/[a-z0-9_]{1,32}\.png$"), "image/png"),
    (re.compile(r"^/arenas/catalog\.json$"), "application/json"),
    (re.compile(r"^/arenas/packs/[a-z0-9_]{1,32}-v\d+\.zip$"), "application/zip"),
    (re.compile(r"^/arenas/thumbs/[a-z0-9_]{1,32}\.png$"), "image/png"),
]

_build_lock = threading.Lock()
_built_fingerprint: object = None
_arena_fingerprint: object = None


def log(msg: str) -> None:
    print(f"{datetime.now():%Y-%m-%d %H:%M:%S} {msg}", flush=True)


def fingerprint(folder: Path = SRC) -> tuple:
    if not folder.is_dir():
        return ()
    return tuple(sorted((str(p.relative_to(folder)), p.stat().st_mtime_ns, p.stat().st_size)
                        for p in folder.rglob("*") if p.is_file()))


def _rebuild_dir(script: Path, src: Path, pub: Path, tag: str) -> None:
    src.mkdir(parents=True, exist_ok=True)
    tmp = DATA / f".{pub.name}-new"
    shutil.rmtree(tmp, ignore_errors=True)
    run = subprocess.run([sys.executable, str(script), str(src), str(tmp)],
                         capture_output=True, text=True)
    for line in (run.stdout + run.stderr).splitlines():
        log(f"[{tag}] {line}")
    if run.returncode != 0:
        shutil.rmtree(tmp, ignore_errors=True)
        log(f"[{tag}] FAILED - still serving the previous catalog")
        return
    old = DATA / f".{pub.name}-old"
    shutil.rmtree(old, ignore_errors=True)
    if pub.exists():
        pub.rename(old)
    tmp.rename(pub)
    shutil.rmtree(old, ignore_errors=True)


def rebuild_if_changed() -> None:
    global _built_fingerprint
    with _build_lock:
        fp = fingerprint(SRC)
        if fp == _built_fingerprint:
            return
        _built_fingerprint = fp
        _rebuild_dir(BUILD_SCRIPT, SRC, PUBLIC, "build")


def rebuild_arenas_if_changed() -> None:
    global _arena_fingerprint
    with _build_lock:
        fp = fingerprint(ARENAS_SRC)
        if fp == _arena_fingerprint:
            return
        _arena_fingerprint = fp
        _rebuild_dir(ARENA_BUILD_SCRIPT, ARENAS_SRC, ARENAS_PUBLIC, "build-arenas")


class Handler(BaseHTTPRequestHandler):
    server_version = "CarWarsLibrary/1"

    def do_HEAD(self) -> None:
        self._serve(send_body=False)

    def do_GET(self) -> None:
        path = self.path.split("?", 1)[0]
        if path.startswith("/admin") and admin.enabled():
            return admin.handle_get(self, STORE, path)
        self._serve(send_body=True)

    def do_POST(self) -> None:
        path, _, query = self.path.partition("?")
        if not (path.startswith("/admin/") and admin.enabled()):
            return self._empty(404)
        admin.handle_post(self, STORE, path, query, rebuild_if_changed)

    def _authorized(self) -> bool:
        if not API_KEY:
            return True
        given = self.headers.get("X-API-Key", "")
        auth = self.headers.get("Authorization", "")
        if not given and auth.startswith("Bearer "):
            given = auth[len("Bearer "):]
        return hmac.compare_digest(given.encode(), API_KEY.encode())

    def _serve(self, send_body: bool) -> None:
        path = self.path.split("?", 1)[0].split("#", 1)[0]
        if path in ("/", "/catalog"):
            path = "/catalog.json"
        if not self._authorized():
            return self._text(401, "401 - API key required (X-API-Key or Authorization: Bearer).\n"
                              "Car Wars: Garage > VEHICLE LIBRARY > SERVER.\n")
        ctype = next((t for rx, t in ALLOWED if rx.match(path)), None)
        if ctype is None:
            return self._empty(404)
        if path == "/catalog.json":
            rebuild_if_changed()
        elif path == "/arenas/catalog.json":
            rebuild_arenas_if_changed()
        file = (ARENAS_PUBLIC / path[len("/arenas/"):]) if path.startswith("/arenas/") else (PUBLIC / path.lstrip("/"))
        if not file.is_file():
            return self._empty(404)
        data = file.read_bytes()
        if path == "/catalog.json":
            catalog = bc.filter_catalog(json.loads(data), self.headers.get(bc.CAPS_HEADER, ""))
            data = (json.dumps(catalog, indent=2) + "\n").encode()
        self.send_response(200)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-cache")
        self.end_headers()
        if send_body:
            self.wfile.write(data)

    def _text(self, code: int, text: str) -> None:
        body = text.encode()
        self.send_response(code)
        self.send_header("Content-Type", "text/plain; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def _empty(self, code: int) -> None:
        self.send_response(code)
        self.send_header("Content-Length", "0")
        self.end_headers()

    def log_message(self, fmt: str, *args) -> None:
        log(f"{self.client_address[0]} {fmt % args}")


def main() -> None:
    rebuild_if_changed()
    rebuild_arenas_if_changed()
    log(f"Car Wars vehicle & arena library on :{PORT}/catalog.json (+ /arenas/catalog.json) "
        f"({'API key required' if API_KEY else 'open, no API key'}), data {DATA}, "
        f"admin panel {'on :' + str(PORT) + '/admin' if admin.enabled() else 'off (no CARWARS_ADMIN_KEY)'}")
    ThreadingHTTPServer(("0.0.0.0", PORT), Handler).serve_forever()


if __name__ == "__main__":
    main()
