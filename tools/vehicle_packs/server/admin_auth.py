"""Login of the `/admin` panel (T-051), like compose-cast's admin: a form on the page (no browser
dialog), then a session cookie (`HttpOnly`, `SameSite=Strict`, path `/admin`, 7 days). One
password: `CARWARS_ADMIN_KEY`. Sessions live in memory (a server restart logs out). Five wrong
passwords from one address within 15 minutes lock that address out for the rest of the window.
"""
import hmac
import secrets
import time

COOKIE = "carwars_admin"
SESSION_TTL_S = 7 * 24 * 3600
MAX_FAILURES = 5
FAILURE_WINDOW_S = 15 * 60


class LockedOut(Exception):
    pass


class AdminAuth:
    def __init__(self, password: str, clock=time.time):
        self.password = password
        self.clock = clock
        self.sessions: dict[str, float] = {}
        self.failures: dict[str, list[float]] = {}

    def login(self, password: str, ip: str) -> str | None:
        """A new session token, None for a wrong password; raises `LockedOut`."""
        now = self.clock()
        recent = [t for t in self.failures.get(ip, []) if now - t < FAILURE_WINDOW_S]
        self.failures[ip] = recent
        if len(recent) >= MAX_FAILURES:
            raise LockedOut()
        if not hmac.compare_digest(password.encode(), self.password.encode()):
            recent.append(now)
            return None
        self.failures.pop(ip, None)
        token = secrets.token_urlsafe(32)
        self.sessions = {t: exp for t, exp in self.sessions.items() if exp > now}
        self.sessions[token] = now + SESSION_TTL_S
        return token

    def valid(self, token: str) -> bool:
        exp = self.sessions.get(token or "")
        return exp is not None and exp > self.clock()

    def logout(self, token: str) -> None:
        self.sessions.pop(token or "", None)


def cookie_token(header: str) -> str:
    for part in (header or "").split(";"):
        name, _, value = part.strip().partition("=")
        if name == COOKIE:
            return value
    return ""


def set_cookie(token: str, max_age: int = SESSION_TTL_S) -> str:
    return f"{COOKIE}={token}; Path=/admin; HttpOnly; SameSite=Strict; Max-Age={max_age}"
