# Car Wars MCP Server

Zero-dependency Python MCP server (`JSON-RPC 2.0`, `stdio` + `Streamable HTTP`) connected to the
real Godot 4 Car Wars simulation (`game/tests/ai_bridge/ai_bridge.tscn`, excluded from Android APK).

## Quick start

### 1. Single client (Antigravity / Claude / Cursor via `stdio`)

Add to your MCP config:

```json
{
  "mcpServers": {
    "car-wars": {
      "command": "python3",
      "args": ["/Users/lukaszjarka/car-wars/tools/mcp/car_wars_mcp.py"]
    }
  }
}
```

Add `"--render"` to `args` if you want a visible Godot window and `get_screenshot` PNGs.

### 2. Two AI agents playing against each other (`Streamable HTTP`)

Start one shared server:

```bash
python3 tools/mcp/car_wars_mcp.py --http 127.0.0.1:8765
# or with live window + screenshots:
python3 tools/mcp/car_wars_mcp.py --http 127.0.0.1:8765 --render
```

Connect **Agent 1** (`slot: 0`) and **Agent 2** (`slot: 1`) to `http://127.0.0.1:8765/mcp`.
When both call `act(..., wait_for_opponent=true, step_ticks=15)`, the server synchronizes turns:
it waits until both agents submit their move, advances deterministic 60 Hz physics by `15` ticks
(0.25 s), and returns each agent's updated state + tactical bearings (`opponent_bearing_deg`,
nearest `?` crate / repair / special).

## Tools

| Tool | Purpose |
|---|---|
| `start_match(car_p1, car_p2, seed, opponent, render)` | Start/reset Sandbox (`opponent`: `"agent"` or `"dummy"`) |
| `get_state(slot)` | Full cars, HP, boost, active weapon + 3-slot inventory, pickups, projectiles, events, tactical bearings |
| `act(slot, steer, throttle, fire_held, boost, special, cycle_weapon, step_ticks, wait_for_opponent)` | Submit controls and step physics |
| `step_simulation(ticks, slot)` | Advance N physics ticks without changing inputs |
| `get_screenshot(camera_slot)` | Capture chase-camera PNG (requires `render=true`) |
| `set_tuning(patch)` | Apply live `TUNE` patch JSON |
| `get_flight_log(limit)` | Read `FlightRecorder` telemetry lines |

## End-to-end test

```bash
python3 tools/mcp/test_mcp_e2e.py
```
