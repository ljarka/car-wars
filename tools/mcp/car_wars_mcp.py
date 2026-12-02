#!/usr/bin/env python3
"""Car Wars MCP Server (pure Python stdlib, JSON-RPC 2.0, stdio + Streamable HTTP).

Lets AI agents play Car Wars against each other (slot 0 vs slot 1) or run automated tests
against the real Godot 4 physics/combat simulation (`game/tests/ai_bridge/ai_bridge.tscn`).

Usage:
  python3 tools/mcp/car_wars_mcp.py                      # stdio MCP (single client / IDE)
  python3 tools/mcp/car_wars_mcp.py --http 127.0.0.1:8765 # Streamable HTTP (2 agents at once)
  python3 tools/mcp/car_wars_mcp.py --render             # windowed Godot (enables screenshots)
"""

from __future__ import annotations

import argparse
import atexit
import json
import os
import platform
import socket
import subprocess
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parents[2]
GAME_DIR = ROOT / "game"
PROTOCOL_VERSION = "2025-03-26"
SERVER_INFO = {"name": "car-wars-mcp", "version": "0.1.0"}


def find_godot_bin() -> str:
    env_bin = os.environ.get("CARWARS_GODOT_BIN")
    if env_bin and os.access(env_bin, os.X_OK):
        return env_bin
    version = (ROOT / ".godot-version").read_text(encoding="utf-8").strip()
    home = Path(os.environ.get("CARWARS_GODOT_HOME", Path.home() / ".local/share/carwars-godot"))
    if platform.system() == "Darwin":
        cand = home / version / "Godot.app/Contents/MacOS/Godot"
    else:
        cand = home / version / f"Godot_v{version}_linux.x86_64"
    if not cand.is_file():
        raise FileNotFoundError(f"Godot {version} not found at {cand}; run ./scripts/install-godot.sh")
    return str(cand)


def pick_free_port() -> int:
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
        s.bind(("127.0.0.1", 0))
        return int(s.getsockname()[1])


class GodotBridgeClient:
    """Manages the Godot AI bridge process and thread-safe TCP JSON-lines RPC."""

    def __init__(
        self, port: int = 0, render: bool = False, connect_only: bool = False, realtime: bool = False
    ) -> None:
        self.port = port or pick_free_port()
        self.render = render
        self.connect_only = connect_only
        self.realtime = realtime
        self._proc: subprocess.Popen[bytes] | None = None
        self._sock: socket.socket | None = None
        self._rfile: Any = None
        self._lock = threading.Lock()
        # 2-agent synchronized turn barrier (when both agents call act(..., wait_for_opponent=True))
        self._turn_cond = threading.Condition()
        self._turn_ready: set[int] = set()
        self._turn_ticks: int = 15
        self._turn_seq: int = 0
        self._turn_result: dict[str, Any] = {}
        atexit.register(self.close)

    def ensure_connected(self, render: bool | None = None) -> None:
        want_render = self.render if render is None else render
        if self._sock is not None and (render is None or want_render == self.render):
            return
        if self._sock is not None and want_render != self.render:
            self.close()
        self.render = want_render
        if not self.connect_only:
            self._spawn_godot()
        self._connect_tcp()

    def _spawn_godot(self) -> None:
        godot = find_godot_bin()
        cmd = [godot]
        if not self.render:
            cmd += ["--headless", "--fixed-fps", "60"]
        cmd += [
            "--path", str(GAME_DIR),
            "res://tests/ai_bridge/ai_bridge.tscn",
            "--", f"--port={self.port}",
        ]
        if self.realtime:
            cmd.append("--realtime")
        self._proc = subprocess.Popen(
            cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, cwd=str(ROOT)
        )
        deadline = time.monotonic() + 20.0
        assert self._proc.stdout is not None
        while time.monotonic() < deadline:
            if self._proc.poll() is not None:
                rem = self._proc.stdout.read().decode("utf-8", errors="replace")
                raise RuntimeError(f"Godot AI bridge exited early ({self._proc.returncode}):\n{rem}")
            line = self._proc.stdout.readline().decode("utf-8", errors="replace")
            if "CARWARS_AI_BRIDGE_READY" in line:
                return
        raise TimeoutError("Timed out waiting for CARWARS_AI_BRIDGE_READY")

    def _connect_tcp(self) -> None:
        deadline = time.monotonic() + 10.0
        last_err: Exception | None = None
        while time.monotonic() < deadline:
            try:
                sock = socket.create_connection(("127.0.0.1", self.port), timeout=15.0)
                sock.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
                self._sock = sock
                self._rfile = sock.makefile("r", encoding="utf-8", newline="\n")
                return
            except OSError as e:
                last_err = e
                time.sleep(0.1)
        raise ConnectionError(f"Could not connect to Godot AI bridge on 127.0.0.1:{self.port}: {last_err}")

    def send(self, payload: dict[str, Any], render: bool | None = None) -> dict[str, Any]:
        with self._lock:
            self.ensure_connected(render=render)
            assert self._sock is not None and self._rfile is not None
            wire = (json.dumps(payload, separators=(",", ":")) + "\n").encode("utf-8")
            self._sock.sendall(wire)
            line = self._rfile.readline()
            if not line:
                raise ConnectionError("Godot AI bridge closed the connection")
            return json.loads(line)

    def synchronized_act(
        self, slot: int, cmd: dict[str, Any], ticks: int, timeout_s: float = 30.0
    ) -> dict[str, Any]:
        """Both agents submit input for slots 0 and 1; once both arrive, steps once for both."""
        self.send(cmd)
        with self._turn_cond:
            my_seq = self._turn_seq
            self._turn_ready.add(slot)
            self._turn_ticks = max(self._turn_ticks, ticks)
            if len(self._turn_ready) >= 2:
                step_ticks = self._turn_ticks
                self._turn_ready.clear()
                self._turn_ticks = 1
                self._turn_result = self.send({"cmd": "step", "ticks": step_ticks})
                self._turn_seq += 1
                self._turn_cond.notify_all()
            else:
                self._turn_cond.wait_for(lambda: self._turn_seq > my_seq, timeout=timeout_s)
                if self._turn_seq == my_seq:
                    # Opponent timed out: step anyway so the match doesn't deadlock
                    step_ticks = self._turn_ticks
                    self._turn_ready.clear()
                    self._turn_ticks = 1
                    self._turn_result = self.send({"cmd": "step", "ticks": step_ticks})
                    self._turn_seq += 1
                    self._turn_cond.notify_all()
            # Return fresh tactical perspective for this slot
            return self.send({"cmd": "get_state", "slot": slot})

    def close(self) -> None:
        if self._sock is not None:
            try:
                self._sock.sendall(b'{"cmd":"quit"}\n')
            except OSError:
                pass
            try:
                self._sock.close()
            except OSError:
                pass
            self._sock = None
            self._rfile = None
        if self._proc is not None:
            try:
                self._proc.wait(timeout=3.0)
            except subprocess.TimeoutExpired:
                self._proc.kill()
            self._proc = None


TOOLS: list[dict[str, Any]] = [
    {
        "name": "start_match",
        "description": (
            "Start or reset a Car Wars Sandbox match. Vehicles spawn with built-in infinite "
            "Machine Gun and can collect up to 3 secondary weapons from ? crates."
        ),
        "inputSchema": {
            "type": "object",
            "properties": {
                "car_p1": {"type": "string", "default": "prototype", "description": "Vehicle ID for slot 0 (prototype, crusher)."},
                "car_p2": {"type": "string", "default": "prototype", "description": "Vehicle ID for slot 1 (prototype, crusher)."},
                "seed": {"type": "integer", "default": 1337, "description": "Deterministic match RNG seed."},
                "opponent": {"type": "string", "enum": ["agent", "dummy"], "default": "agent", "description": "'agent' for AI vs AI, 'dummy' for built-in DummyDriver on slot 1."},
                "render": {"type": "boolean", "default": False, "description": "Launch windowed Godot so get_screenshot works."},
            },
        },
    },
    {
        "name": "get_state",
        "description": (
            "Read current match state: both cars (pos, speed, HP, boost, active weapon, 3-slot "
            "inventory, special charges), pickups, projectiles, events, and tactical bearings "
            "(opponent_bearing_deg: 0=ahead, +=steer right, -=steer left)."
        ),
        "inputSchema": {
            "type": "object",
            "properties": {
                "slot": {"type": "integer", "enum": [0, 1], "default": 0, "description": "Perspective slot for tactical bearings."},
            },
        },
    },
    {
        "name": "act",
        "description": (
            "Submit driving & combat controls for a player slot (0 or 1). Set step_ticks > 0 to "
            "advance simulation immediately (15 ticks = 0.25s at 60 Hz), or step_ticks = 0 to "
            "queue inputs before calling step_simulation. Set wait_for_opponent=true in 2-agent "
            "HTTP mode to synchronize turns."
        ),
        "inputSchema": {
            "type": "object",
            "required": ["slot"],
            "properties": {
                "slot": {"type": "integer", "enum": [0, 1]},
                "steer": {"type": "number", "minimum": -1.0, "maximum": 1.0, "description": "-1 full left .. +1 full right."},
                "throttle": {"type": "number", "minimum": -1.0, "maximum": 1.0, "description": "+1 full gas, 0 brake, -1 reverse."},
                "fire_held": {"type": "boolean", "description": "Hold primary/secondary fire."},
                "boost": {"type": "boolean", "default": False, "description": "Trigger Boost (one-shot)."},
                "special": {"type": "boolean", "default": False, "description": "Trigger Vehicle Special (one-shot)."},
                "cycle_weapon": {"type": "boolean", "default": False, "description": "Cycle carried secondary weapons + default MG (one-shot)."},
                "step_ticks": {"type": "integer", "minimum": 0, "maximum": 600, "default": 15, "description": "Physics ticks (60 Hz) to advance after applying input."},
                "wait_for_opponent": {"type": "boolean", "default": False, "description": "Wait until both slots submit before stepping."},
            },
        },
    },
    {
        "name": "step_simulation",
        "description": "Advance deterministic 60 Hz physics simulation by N ticks without changing inputs.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "ticks": {"type": "integer", "minimum": 1, "maximum": 600, "default": 15},
                "slot": {"type": "integer", "enum": [0, 1], "default": 0},
            },
        },
    },
    {
        "name": "get_screenshot",
        "description": "Capture a PNG screenshot from slot 0 or slot 1 chase camera (requires render=true).",
        "inputSchema": {
            "type": "object",
            "properties": {
                "camera_slot": {"type": "integer", "enum": [0, 1], "default": 0},
            },
        },
    },
    {
        "name": "set_tuning",
        "description": "Apply a live tuning patch (same keys as game/config/default_tuning.json).",
        "inputSchema": {
            "type": "object",
            "required": ["patch"],
            "properties": {"patch": {"type": "object"}},
        },
    },
    {
        "name": "get_flight_log",
        "description": "Read recent FlightRecorder telemetry lines (sim events, hits, pickups, errors).",
        "inputSchema": {
            "type": "object",
            "properties": {"limit": {"type": "integer", "minimum": 1, "maximum": 150, "default": 30}},
        },
    },
    {
        "name": "get_match_log",
        "description": (
            "Read the complete chronological sim_event log of the current match (up to 2000 lines: "
            "every pickup, shot, hit, ram, slow-mo trigger, compactor event, and KO) for post-match "
            "player-perspective analysis."
        ),
        "inputSchema": {"type": "object", "properties": {}},
    },
]


class McpDispatcher:
    def __init__(self, bridge: GodotBridgeClient) -> None:
        self.bridge = bridge

    def handle_jsonrpc(self, msg: dict[str, Any]) -> dict[str, Any] | None:
        req_id = msg.get("id")
        method = msg.get("method", "")
        params = msg.get("params") or {}
        if method == "notifications/initialized" or req_id is None:
            return None
        try:
            if method == "initialize":
                result = {
                    "protocolVersion": PROTOCOL_VERSION,
                    "capabilities": {"tools": {}},
                    "serverInfo": SERVER_INFO,
                }
            elif method == "ping":
                result = {}
            elif method == "tools/list":
                result = {"tools": TOOLS}
            elif method == "tools/call":
                result = self._call_tool(params.get("name", ""), params.get("arguments") or {})
            else:
                return self._error(req_id, -32601, f"Method not found: {method}")
            return {"jsonrpc": "2.0", "id": req_id, "result": result}
        except Exception as exc:
            return self._error(req_id, -32000, str(exc))

    def _call_tool(self, name: str, args: dict[str, Any]) -> dict[str, Any]:
        if name == "start_match":
            render = bool(args.get("render", self.bridge.render))
            resp = self.bridge.send(
                {
                    "cmd": "reset",
                    "car_p1": str(args.get("car_p1", "prototype")),
                    "car_p2": str(args.get("car_p2", "prototype")),
                    "seed": int(args.get("seed", 1337)),
                    "opponent": str(args.get("opponent", "agent")),
                    "slot": 0,
                },
                render=render,
            )
            return self._text_result(resp)
        if name == "get_state":
            resp = self.bridge.send({"cmd": "get_state", "slot": int(args.get("slot", 0))})
            return self._text_result(resp)
        if name == "act":
            slot = int(args["slot"])
            cmd: dict[str, Any] = {"cmd": "set_input", "slot": slot}
            for k in ("steer", "throttle", "fire_held", "boost", "special", "cycle_weapon"):
                if k in args:
                    cmd[k] = args[k]
            ticks = int(args.get("step_ticks", 15))
            if bool(args.get("wait_for_opponent", False)) and ticks > 0:
                resp = self.bridge.synchronized_act(slot, cmd, ticks)
            else:
                resp = self.bridge.send(cmd)
                if ticks > 0:
                    resp = self.bridge.send({"cmd": "step", "ticks": ticks, "slot": slot})
            return self._text_result(resp)
        if name == "step_simulation":
            resp = self.bridge.send(
                {"cmd": "step", "ticks": int(args.get("ticks", 15)), "slot": int(args.get("slot", 0))}
            )
            return self._text_result(resp)
        if name == "get_screenshot":
            resp = self.bridge.send({"cmd": "screenshot", "camera_slot": int(args.get("camera_slot", 0))})
            if not resp.get("ok"):
                return {"content": [{"type": "text", "text": json.dumps(resp)}], "isError": True}
            return {
                "content": [
                    {"type": "image", "data": resp["png_base64"], "mimeType": "image/png"},
                    {"type": "text", "text": json.dumps({"w": resp["w"], "h": resp["h"]})},
                ]
            }
        if name == "set_tuning":
            resp = self.bridge.send({"cmd": "set_tuning", "patch": args.get("patch", {})})
            return self._text_result(resp)
        if name == "get_flight_log":
            resp = self.bridge.send({"cmd": "get_flight_log", "limit": int(args.get("limit", 30))})
            return self._text_result(resp)
        if name == "get_match_log":
            resp = self.bridge.send({"cmd": "get_match_log"})
            return self._text_result(resp)
        raise ValueError(f"Unknown tool: {name}")

    @staticmethod
    def _text_result(resp: dict[str, Any]) -> dict[str, Any]:
        return {
            "content": [{"type": "text", "text": json.dumps(resp)}],
            "isError": not bool(resp.get("ok", True)),
        }

    @staticmethod
    def _error(req_id: Any, code: int, message: str) -> dict[str, Any]:
        return {"jsonrpc": "2.0", "id": req_id, "error": {"code": code, "message": message}}


def run_stdio(dispatcher: McpDispatcher) -> None:
    for raw in sys.stdin:
        line = raw.strip()
        if not line:
            continue
        reply = dispatcher.handle_jsonrpc(json.loads(line))
        if reply is not None:
            sys.stdout.write(json.dumps(reply, separators=(",", ":")) + "\n")
            sys.stdout.flush()


def run_http(dispatcher: McpDispatcher, host: str, port: int) -> None:
    class Handler(BaseHTTPRequestHandler):
        def do_POST(self) -> None:
            if self.path not in ("/", "/mcp"):
                self.send_error(404)
                return
            length = int(self.headers.get("Content-Length", "0"))
            body = json.loads(self.rfile.read(length).decode("utf-8"))
            reply = dispatcher.handle_jsonrpc(body)
            if reply is None:
                self.send_response(202)
                self.end_headers()
                return
            data = json.dumps(reply, separators=(",", ":")).encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)

        def log_message(self, _fmt: str, *_args: Any) -> None:
            pass

    srv = ThreadingHTTPServer((host, port), Handler)
    print(f"Car Wars MCP HTTP listening on http://{host}:{port}/mcp", file=sys.stderr, flush=True)
    try:
        srv.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        srv.server_close()


def main() -> None:
    ap = argparse.ArgumentParser(description="Car Wars MCP Server")
    ap.add_argument("--http", metavar="HOST:PORT", help="Serve Streamable HTTP MCP (e.g. 127.0.0.1:8765)")
    ap.add_argument("--bridge-port", type=int, default=0, help="Godot TCP bridge port (0 = auto)")
    ap.add_argument("--connect-only", action="store_true", help="Connect to an existing Godot bridge")
    ap.add_argument("--render", action="store_true", help="Launch windowed Godot for screenshots")
    ap.add_argument("--realtime", action="store_true", help="Run Godot unpaused at 60 FPS (smooth --watch)")
    args = ap.parse_args()
    bridge = GodotBridgeClient(
        port=args.bridge_port, render=args.render, connect_only=args.connect_only, realtime=args.realtime
    )
    dispatcher = McpDispatcher(bridge)
    try:
        if args.http:
            host, port_str = args.http.rsplit(":", 1)
            run_http(dispatcher, host, int(port_str))
        else:
            run_stdio(dispatcher)
    finally:
        bridge.close()


if __name__ == "__main__":
    main()
