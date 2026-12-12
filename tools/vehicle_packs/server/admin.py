"""`/admin` routes of the vehicle library server (T-051): the owner's panel (`admin.html`).

Login form on the page + session cookie (`admin_auth.py`), password = `CARWARS_ADMIN_KEY` (unset =
no panel, 404). This key is not the game's `CARWARS_API_KEY`: every phone knows that one. Changes
are POSTs that must also carry `X-CarWars-Admin: 1` (only the panel's own page sends it).

GET  /admin                              the panel, or the login form without a session
POST /admin/login (form: password)   POST /admin/logout
GET  /admin/api/packs                    {"packs": [...], "roster", "specials", "limits"}
GET  /admin/model/<area>/<id>.glb        the model (3D view)
GET  /admin/thumb/<area>/<id>.png        picture (thumb.png or rendered, cached)
POST /admin/api/publish?id=   /unpublish?id=   /delete?area=&id=
POST /admin/api/upload?id=&name=&base=&special=&forward=   body = model.glb
POST /admin/api/thumb?area=&id=          body = PNG (the 3D view's current frame)
"""
import html
import json
import os
import re
from pathlib import Path
from urllib.parse import parse_qs

from admin_auth import AdminAuth, LockedOut, cookie_token, set_cookie
from admin_store import Store, bc

HERE = Path(__file__).resolve().parent
ADMIN_KEY = os.environ.get("CARWARS_ADMIN_KEY", "").strip()
FILE_RX = re.compile(r"^/admin/(model|thumb)/(live|staging)/([a-z0-9_]{1,32})\.(glb|png)$")
MAX_UPLOAD = (bc.TUNING["packs.max_glb_mb"] + 1) * bc.MB
AUTH = AdminAuth(ADMIN_KEY)


def enabled() -> bool:
    return bool(ADMIN_KEY)


def _authorized(handler) -> bool:
    return AUTH.valid(cookie_token(handler.headers.get("Cookie", "")))


def _deny(handler) -> None:
    _json(handler, 401, {"error": "zaloguj się ponownie"})


def _login_page(handler, code: int, error: str = "") -> None:
    page = (HERE / "admin_login.html").read_text().replace("{{error}}", html.escape(error))
    _send(handler, code, page.encode(), "text/html; charset=utf-8")


def _redirect(handler, cookie: str) -> None:
    handler.send_response(303)
    handler.send_header("Location", "/admin")
    handler.send_header("Set-Cookie", cookie)
    handler.send_header("Content-Length", "0")
    handler.end_headers()


def _login(handler, body: bytes) -> None:
    password = parse_qs(body.decode(errors="replace")).get("password", [""])[0]
    try:
        token = AUTH.login(password, handler.client_address[0])
    except LockedOut:
        return _login_page(handler, 429, "Za dużo błędnych prób. Spróbuj za 15 minut.")
    if token is None:
        return _login_page(handler, 401, "Błędne hasło.")
    _redirect(handler, set_cookie(token))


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
        return _login_page(handler, 200) if path in ("/admin", "/admin/") else _deny(handler)
    if path in ("/admin", "/admin/"):
        return _send(handler, 200, (HERE / "admin.html").read_bytes(), "text/html; charset=utf-8")
    if path == "/admin/api/packs":
        limits = {k.split(".", 1)[1]: v for k, v in bc.TUNING.items() if k.startswith("packs.")}
        return _json(handler, 200, {"packs": store.packs(), "roster": bc.ROSTER, "served": store.served(),
                                    "games": [v for v, _ in bc.GAME_CAPS],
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
    length = int(handler.headers.get("Content-Length") or 0)
    if path == "/admin/login":
        return _login(handler, handler.rfile.read(min(length, 4096)))
    if path == "/admin/logout":
        AUTH.logout(cookie_token(handler.headers.get("Cookie", "")))
        return _redirect(handler, set_cookie("", 0))
    if not _authorized(handler):
        return _deny(handler)
    if handler.headers.get("X-CarWars-Admin") != "1":
        return _json(handler, 403, {"error": "brak nagłówka X-CarWars-Admin"})
    if length > MAX_UPLOAD:
        return _json(handler, 413, {"error": "plik za duży"})
    body = handler.rfile.read(length) if length else b""
    q = {k: v[0] for k, v in parse_qs(query).items()}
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
