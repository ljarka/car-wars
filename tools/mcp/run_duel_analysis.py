#!/usr/bin/env python3
"""Multi-round AI-vs-AI combat runner & automated bug/balance analyzer over Car Wars MCP."""

from __future__ import annotations

import json
import math
import socket
import subprocess
import sys
import threading
import time
import urllib.request
from collections import Counter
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
    if "error" in res:
        raise RuntimeError(f"MCP error: {res['error']}")
    return json.loads(res["result"]["content"][0]["text"])


EXPLORE_WAYPOINTS: list[tuple[float, float]] = [
    (22.0, -18.0), (-22.0, -18.0), (-22.0, 18.0), (22.0, 18.0),
]


def _bearing_to(me: dict[str, Any], wx: float, wz: float) -> tuple[float, float]:
    px, _, pz = me["pos"]
    fwd = me.get("forward", [0.0, 0.0, -1.0])
    dx, dz = wx - px, wz - pz
    dist = math.hypot(dx, dz)
    if dist < 0.01:
        return 0.0, 0.0
    fx, fz = float(fwd[0]), float(fwd[2])
    dot = (fx * dx + fz * dz) / max(math.hypot(fx, fz) * dist, 1e-6)
    cross = fx * dz - fz * dx
    return math.degrees(math.atan2(cross, max(-1.0, min(1.0, dot)))), dist


def decide_action(st: dict[str, Any], slot: int, turn: int, explore_s: float = 0.0) -> dict[str, Any]:
    me = st["cars"][slot]
    tac = st["tactical"]
    lidar = tac.get("lidar_m", {})
    front = float(lidar.get("front", 25.0))
    fl = float(lidar.get("front_left", 25.0))
    fr = float(lidar.get("front_right", 25.0))

    exploring = float(st.get("sim_time_s", 0.0)) < explore_s
    # Goal selection: explore sandbox waypoints first, then repair / crates / fight
    target_bearing = float(tac["opponent_bearing_deg"])
    target_dist = float(tac["opponent_distance_m"])
    repair = tac.get("nearest_repair") or {}
    crate = tac.get("nearest_crate") or {}
    special = tac.get("nearest_special") or {}

    if exploring:
        wp_idx = (int(float(st.get("sim_time_s", 0.0)) / 3.5) + slot * 2) % len(EXPLORE_WAYPOINTS)
        wx, wz = EXPLORE_WAYPOINTS[wp_idx]
        target_bearing, target_dist = _bearing_to(me, wx, wz)
    elif me["hp"] < me["max_hp"] * 0.6 and repair and float(repair["distance_m"]) < 35.0:
        target_bearing = float(repair["bearing_deg"])
        target_dist = float(repair["distance_m"])
    elif special and me["special_charges"] < me["special_max"] and float(special["distance_m"]) < 30.0:
        target_bearing = float(special["bearing_deg"])
        target_dist = float(special["distance_m"])
    elif len(me["inventory"]) < 2 and crate and float(crate["distance_m"]) < 40.0:
        target_bearing = float(crate["bearing_deg"])
        target_dist = float(crate["distance_m"])

    # Obstacle avoidance via 5-ray lidar
    throttle = 0.85 if exploring else 0.95
    if front < 4.5:
        throttle = -0.8
        steer = -1.0 if fl > fr else 1.0
    else:
        steer = max(-1.0, min(1.0, target_bearing / 32.0))
        if fl < 7.0 and fl < fr:
            steer = max(steer, 0.7)
        elif fr < 7.0 and fr < fl:
            steer = min(steer, -0.7)

    foe_bearing = abs(float(tac["opponent_bearing_deg"]))
    foe_dist = float(tac["opponent_distance_m"])
    fire_held = (not exploring) and foe_bearing < 28.0 and foe_dist < 50.0
    if not exploring and me["active_weapon"] == "wpn:mine":
        fire_held = foe_dist < 16.0
    elif not exploring and me["active_weapon"] == "wpn:sky_mortar":
        fire_held = foe_dist < 70.0

    use_boost = me["boost"] >= 40.0 and front > 14.0 and abs(target_bearing) < 20.0 and target_dist > 12.0
    use_special = (not exploring) and me["special_charges"] > 0 and foe_dist < 9.5 and foe_bearing < 28.0
    cycle_weapon = (not exploring) and len(me["inventory"]) >= 2 and turn % 16 == 15

    return {
        "slot": slot,
        "steer": round(steer, 3),
        "throttle": throttle,
        "fire_held": fire_held,
        "boost": use_boost,
        "special": use_special,
        "cycle_weapon": cycle_weapon,
        "step_ticks": 15,
        "wait_for_opponent": True,
    }


def run_round(
    url: str, round_idx: int, car_p1: str, car_p2: str, seed: int,
    max_s: float = 55.0, realtime: bool = False, explore_s: float = 0.0,
) -> dict[str, Any]:
    max_turns = int(max_s / (0.08 if realtime else 0.25))
    start = tool(url, 10 + round_idx * 1000, "start_match", {
        "car_p1": car_p1, "car_p2": car_p2, "seed": seed, "opponent": "agent",
    })
    assert start["ok"], start
    stop_flag = threading.Event()
    damage_by_source: Counter[str] = Counter()
    shots_by_weapon: Counter[str] = Counter()
    pickups_by_kind: Counter[str] = Counter()
    max_inv = [0, 0]
    stuck_turns = [0, 0]
    stuck_incidents = [0, 0]
    anomalies: list[str] = []
    errors: list[Exception] = []
    final_state: dict[str, Any] = start["state"]
    slowmo_turns = 0
    seen_event_lock = threading.Lock()

    def agent(slot: int) -> None:
        nonlocal final_state, slowmo_turns
        try:
            st = tool(url, round_idx * 1000 + 100 + slot, "get_state", {"slot": slot})["state"]
            for turn in range(max_turns):
                if stop_flag.is_set():
                    break
                act = decide_action(st, slot, turn, explore_s=explore_s)
                if realtime:
                    act["step_ticks"] = 0
                    act["wait_for_opponent"] = False
                    tool(url, round_idx * 1000 + 200 + slot * 300 + turn, "act", act)
                    time.sleep(0.08)
                    st = tool(url, round_idx * 1000 + 800 + slot * 300 + turn, "get_state", {"slot": slot})["state"]
                else:
                    resp = tool(url, round_idx * 1000 + 200 + slot * 300 + turn, "act", act)
                    st = resp["state"]
                me = st["cars"][slot]
                max_inv[slot] = max(max_inv[slot], len(me["inventory"]))

                # Check physics anomalies
                x, y, z = me["pos"]
                spd = float(me["speed_mps"])
                if y < -1.0 or abs(x) > 45.0 or abs(z) > 45.0:
                    anomalies.append(f"t={st['sim_time_s']}s slot={slot} OOB pos={[x, y, z]}")
                if spd > 70.0:
                    anomalies.append(f"t={st['sim_time_s']}s slot={slot} speed_spike={spd}")
                if act["throttle"] > 0.5 and spd < 1.0:
                    stuck_turns[slot] += 1
                    if stuck_turns[slot] == 6:  # 1.5s stuck
                        stuck_incidents[slot] += 1
                else:
                    stuck_turns[slot] = 0

                if slot == 0:
                    final_state = st
                    if float(st["time_scale"]) < 0.99:
                        slowmo_turns += 1
                    with seen_event_lock:
                        for ev in st.get("events", []):
                            kind = ev["kind"]
                            d = ev["data"]
                            if kind == "hit_confirmed":
                                damage_by_source[str(d.get("source", "unknown"))] += int(d.get("dmg", 0))
                            elif kind == "weapon_fired":
                                shots_by_weapon[str(d.get("weapon_id", "unknown"))] += 1
                            elif kind == "pickup_collected":
                                pickups_by_kind[str(d.get("kind", "unknown"))] += 1

                if not st["cars"][0]["alive"] or not st["cars"][1]["alive"]:
                    stop_flag.set()
                    break
        except Exception as exc:
            errors.append(exc)
            stop_flag.set()

    t0 = threading.Thread(target=agent, args=(0,))
    t1 = threading.Thread(target=agent, args=(1,))
    t0.start()
    t1.start()
    t0.join(timeout=60.0)
    t1.join(timeout=60.0)
    if errors:
        raise errors[0]
    if realtime and (not final_state["cars"][0]["alive"] or not final_state["cars"][1]["alive"]):
        time.sleep(1.8)  # let the viewer enjoy the KO slow-mo & wreck before the next round

    log_lines = tool(url, round_idx * 1000 + 998, "get_flight_log", {"limit": 150})["lines"]
    match_log = tool(url, round_idx * 1000 + 999, "get_match_log")["lines"]
    err_lines = [ln for ln in log_lines if "[ERR]" in ln]
    if err_lines:
        anomalies.extend([f"ERR: {e}" for e in err_lines[:5]])

    c0, c1 = final_state["cars"][0], final_state["cars"][1]
    winner = "draw"
    if c0["alive"] and not c1["alive"]:
        winner = f"P1({car_p1})"
    elif c1["alive"] and not c0["alive"]:
        winner = f"P2({car_p2})"
    return {
        "matchup": f"{car_p1} vs {car_p2} (seed={seed})",
        "winner": winner,
        "duration_s": final_state["sim_time_s"],
        "end_hp": [c0["hp"], c1["hp"]],
        "max_inv": max_inv,
        "stuck_incidents": stuck_incidents,
        "slowmo_turns": slowmo_turns,
        "damage_by_source": dict(damage_by_source),
        "shots_by_weapon": dict(shots_by_weapon),
        "pickups": dict(pickups_by_kind),
        "anomalies": anomalies,
        "match_log": match_log,
        "flight_log_tail": log_lines[-20:],
    }


def main() -> None:
    watch = "--watch" in sys.argv
    explore_s = 0.0
    if "--explore" in sys.argv:
        idx = sys.argv.index("--explore")
        explore_s = float(sys.argv[idx + 1]) if idx + 1 < len(sys.argv) else 12.0
    port = pick_port()
    url = f"http://127.0.0.1:{port}/mcp"
    mcp_cmd = [sys.executable, str(MCP_SCRIPT), "--http", f"127.0.0.1:{port}"]
    if watch:
        mcp_cmd += ["--render", "--realtime"]
    proc = subprocess.Popen(
        mcp_cmd,
        stdout=subprocess.PIPE, stderr=subprocess.PIPE, cwd=str(ROOT),
    )
    try:
        deadline = time.monotonic() + 10.0
        while time.monotonic() < deadline:
            try:
                rpc(url, 1, "initialize", {"clientInfo": {"name": "duel-analyzer"}})
                break
            except Exception:
                time.sleep(0.1)
        matchups = [
            ("crusher", "prototype", 101),
            ("prototype", "crusher", 202),
            ("prototype", "prototype", 303),
            ("crusher", "crusher", 404),
        ]
        results = [
            run_round(url, i, c1, c2, sd, realtime=watch, explore_s=explore_s)
            for i, (c1, c2, sd) in enumerate(matchups)
        ]
        report_dir = ROOT / "build/duel_reports"
        report_dir.mkdir(parents=True, exist_ok=True)
        report_path = report_dir / "latest_duel.md"
        md: list[str] = ["# Car Wars AI Duel Analysis Report\n"]
        for r in results:
            md.append(f"## {r['matchup']} — Winner: {r['winner']} ({r['duration_s']}s)\n")
            md.append(f"- End HP: `{r['end_hp']}` | Max inventory: `{r['max_inv']}` | Slow-mo turns: `{r['slowmo_turns']}` | Stuck: `{r['stuck_incidents']}`")
            md.append(f"- Damage: `{r['damage_by_source']}` | Shots: `{r['shots_by_weapon']}` | Pickups: `{r['pickups']}`")
            md.append(f"- Anomalies: `{r['anomalies']}`\n")
            md.append("### Key Match Events (excluding raw weapon_fired spam)\n```")
            key_lines = [ln for ln in r["match_log"] if "[weapon_fired]" not in ln]
            md.extend(key_lines[:80])
            md.append("```\n")
            md.append("### FlightRecorder Tail\n```")
            md.extend(r["flight_log_tail"])
            md.append("```\n")
        report_path.write_text("\n".join(md), encoding="utf-8")
        summary = [{k: v for k, v in r.items() if k not in ("match_log", "flight_log_tail")} for r in results]
        print(f"Saved full game log report to {report_path}")
        print(json.dumps(summary, indent=2))
    finally:
        proc.terminate()
        try:
            proc.wait(timeout=5.0)
        except subprocess.TimeoutExpired:
            proc.kill()


if __name__ == "__main__":
    main()
