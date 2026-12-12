"""`/admin` routes of the vehicle library server (T-051): the owner's panel (`admin.html`).

HTTP Basic auth, any user name, password = `CARWARS_ADMIN_KEY` (unset = no panel, 404). This
key is not the game's `CARWARS_API_KEY`: every phone knows that one. Changes are POSTs that must
carry `X-CarWars-Admin: 1` (a browser only sends a custom header from the panel's own page, so
another site cannot post a form here).

GET  /admin                              the panel
GET  /admin/api/packs                    {"packs": [...], "roster", "specials", "limits"}
GET  /admin/model/<area>/<id>.glb        the model (3D view)
GET  /admin/thumb/<area>/<id>.png        picture (thumb.png or rendered, cached)
POST /admin/api/publish?id=   /unpublish?id=   /delete?area=&id=
POST /admin/api/upload?id=&name=&base=&special=&forward=   body = model.glb
POST /admin/api/thumb?area=&id=          body = PNG (the 3D view's current frame)
"""
import base64
import hmac
import json
import os
import re
from pathlib import Path
from urllib.parse import parse_qs

from admin_store import Store, bc

HERE = Path(__file__).resolve().parent
ADMIN_KEY = os.environ.get("CARWARS_ADMIN_KEY", "").strip()
FILE_RX = re.compile(r"^/admin/(model|thumb)/(live|staging)/([a-z0-9_]{1,32})\.(glb|png)$")
MAX_UPLOAD = (bc.TUNING["packs.max_glb_mb"] + 1) * bc.MB


def enabled() -> bool:
    return bool(ADMIN_KEY)


def _authorized(handler) -> bool:
    auth = handler.headers.get("Authorization", "")
    if not auth.startswith("Basic "):
        return False
    try:
        _, _, password = base64.b64decode(auth[6:]).decode().partition(":")
    except ValueError:
        return False
    return hmac.compare_digest(password.encode(), ADMIN_KEY.encode())


def _deny(handler) -> None:
    handler.send_response(401)
    handler.send_header("WWW-Authenticate", 'Basic realm="Car Wars admin", charset="UTF-8"')
    handler.send_header("Content-Length", "0")
    handler.end_headers()


def _send(handler, code: int, body: bytes, ctype: str) -> None:
    handler.send_response(code)
    handler.send_header("Content-Type", ctype)
    handler.send_header("Content-Length", str(len(body)))
    handler.send_header("Cache-Control", "no-store")
    handler.end_headers()
    handler.wfile.write(body)


def _json(handler, code: int, data: object) -> None:
    _send(handler, code, json.dumps(data, ensure_ascii=False).encode(), "application/json; charset=utf-8")


def handle_get(handler, store: Store, path: str) -> None:
    if not _authorized(handler):
        return _deny(handler)
    if path in ("/admin", "/admin/"):
        return _send(handler, 200, (HERE / "admin.html").read_bytes(), "text/html; charset=utf-8")
    if path == "/admin/api/packs":
        limits = {k.split(".", 1)[1]: v for k, v in bc.TUNING.items() if k.startswith("packs.")}
        return _json(handler, 200, {"packs": store.packs(), "roster": bc.ROSTER, "served": store.served(),
                                    "specials": sorted(bc.SPECIALS), "limits": limits})
    match = FILE_RX.match(path)
    if not match or (match.group(1) == "model") != (match.group(4) == "glb"):
        return _send(handler, 404, b"", "text/plain")
    kind, area, pid = match.group(1), match.group(2), match.group(3)
    try:
        if kind == "model":
            return _send(handler, 200, store.model_bytes(area, pid), "model/gltf-binary")
        png = store.thumb(area, pid)
    except ValueError:
        return _send(handler, 404, b"", "text/plain")
    return _send(handler, 200 if png else 404, png, "image/png")


def handle_post(handler, store: Store, path: str, query: str, on_change) -> None:
    if not _authorized(handler):
        return _deny(handler)
    if handler.headers.get("X-CarWars-Admin") != "1":
        return _json(handler, 403, {"error": "brak nagłówka X-CarWars-Admin"})
    q = {k: v[0] for k, v in parse_qs(query).items()}
    length = int(handler.headers.get("Content-Length") or 0)
    if length > MAX_UPLOAD:
        return _json(handler, 413, {"error": "plik za duży"})
    body = handler.rfile.read(length) if length else b""
    try:
        if path == "/admin/api/publish":
            store.publish(q.get("id", ""))
        elif path == "/admin/api/unpublish":
            store.unpublish(q.get("id", ""))
        elif path == "/admin/api/delete":
            store.delete(q.get("area", ""), q.get("id", ""))
        elif path == "/admin/api/upload":
            store.upload(q.get("id", ""), body, q.get("name", ""), q.get("base", ""),
                         q.get("special", ""), q.get("forward", ""))
        elif path == "/admin/api/thumb":
            store.set_thumb(q.get("area", ""), q.get("id", ""), body)
        else:
            return _json(handler, 404, {"error": "nieznana akcja"})
    except ValueError as err:
        return _json(handler, 400, {"error": str(err)})
    on_change()
    return _json(handler, 200, {"ok": True})
