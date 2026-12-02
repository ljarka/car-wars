#!/usr/bin/env python3
"""End-to-end test: two independent AI agents battle over Car Wars MCP HTTP server."""

from __future__ import annotations

import json
import socket
import subprocess
import sys
import threading
import time
import urllib.request
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parents[2]
MCP_SCRIPT = ROOT / "tools/mcp/car_wars_mcp.py"


def pick_port() -> int:
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
        s.bind(("127.0.0.1", 0))
        return int(s.getsockname()[1])


def rpc(url: str, req_id: int, method: str, params: dict[str, Any] | None = None) -> dict[str, Any]:
    body = json.dumps({"jsonrpc": "2.0", "id": req_id, "method": method, "params": params or {}}).encode()
    req = urllib.request.Request(url, data=body, headers={"Content-Type": "application/json"}, method="POST")
    with urllib.request.urlopen(req, timeout=30.0) as resp:
        return json.loads(resp.read().decode("utf-8"))


def tool(url: str, req_id: int, name: str, args: dict[str, Any] | None = None) -> dict[str, Any]:
    res = rpc(url, req_id, "tools/call", {"name": name, "arguments": args or {}})
    assert "error" not in res, f"MCP error: {res}"
    text = res["result"]["content"][0]["text"]
    return json.loads(text)


def main() -> None:
    port = pick_port()
    url = f"http://127.0.0.1:{port}/mcp"
    proc = subprocess.Popen(
        [sys.executable, str(MCP_SCRIPT), "--http", f"127.0.0.1:{port}"],
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        cwd=str(ROOT),
    )
    try:
        # Wait for HTTP server
        deadline = time.monotonic() + 10.0
        while time.monotonic() < deadline:
            try:
                init = rpc(url, 1, "initialize", {"clientInfo": {"name": "e2e"}})
                assert init["result"]["serverInfo"]["name"] == "car-wars-mcp"
                break
            except Exception:
                time.sleep(0.1)
        else:
            raise TimeoutError("MCP HTTP server did not start")

        tools_res = rpc(url, 2, "tools/list")
        names = [t["name"] for t in tools_res["result"]["tools"]]
        assert {"start_match", "get_state", "act", "step_simulation", "get_screenshot", "set_tuning", "get_flight_log"} <= set(names)

        match = tool(url, 3, "start_match", {"car_p1": "crusher", "car_p2": "prototype", "seed": 42, "opponent": "agent"})
        assert match["ok"], match
        cars = match["state"]["cars"]
        assert cars[0]["vehicle_id"] == "crusher"
        assert cars[1]["vehicle_id"] == "prototype"
        assert cars[0]["active_weapon"] == "wpn:machine_gun" and cars[0]["active_ammo"] == -1
        assert cars[1]["active_weapon"] == "wpn:machine_gun" and cars[1]["active_ammo"] == -1
        start_hp = [cars[0]["hp"], cars[1]["hp"]]

        # Run 2 concurrent AI agent threads steering toward each other and firing for 12 synchronized turns (3s)
        errors: list[Exception] = []
        final_states: dict[int, dict[str, Any]] = {}

        def agent_loop(slot: int) -> None:
            try:
                st = tool(url, 100 + slot, "get_state", {"slot": slot})["state"]
                for turn in range(12):
                    tac = st["tactical"]
                    bearing = float(tac["opponent_bearing_deg"])
                    steer = max(-1.0, min(1.0, bearing / 35.0))
                    fire = abs(bearing) < 30.0
                    resp = tool(
                        url,
                        200 + slot * 50 + turn,
                        "act",
                        {
                            "slot": slot,
                            "steer": steer,
                            "throttle": 0.9,
                            "fire_held": fire,
                            "boost": turn == 0,
                            "step_ticks": 15,
                            "wait_for_opponent": True,
                        },
                    )
                    assert resp["ok"], resp
                    st = resp["state"]
                final_states[slot] = st
            except Exception as exc:
                errors.append(exc)

        t0 = threading.Thread(target=agent_loop, args=(0,))
        t1 = threading.Thread(target=agent_loop, args=(1,))
        t0.start()
        t1.start()
        t0.join(timeout=40.0)
        t1.join(timeout=40.0)
        assert not errors, f"Agent errors: {errors}"

        end_state = final_states[0]
        assert end_state["tick"] == 180, f"Expected 180 ticks (12 * 15), got {end_state['tick']}"
        end_hp = [end_state["cars"][0]["hp"], end_state["cars"][1]["hp"]]
        assert end_hp[0] < start_hp[0] or end_hp[1] < start_hp[1], f"Expected combat damage, HP stayed {start_hp} -> {end_hp}"

        log = tool(url, 999, "get_flight_log", {"limit": 10})
        assert log["ok"] and len(log["lines"]) > 0, "Expected FlightRecorder telemetry"
        print(
            f"E2E OK: 180 ticks (3.0s), Crusher HP {start_hp[0]}->{end_hp[0]}, "
            f"Prototype HP {start_hp[1]}->{end_hp[1]}, log lines={len(log['lines'])}"
        )
    finally:
        proc.terminate()
        try:
            proc.wait(timeout=5.0)
        except subprocess.TimeoutExpired:
            proc.kill()


if __name__ == "__main__":
    main()
