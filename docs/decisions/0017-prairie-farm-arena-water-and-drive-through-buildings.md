# 0017 — Prairie Farm Arena, Shallow Water & Drive-Through Buildings

- Status: Accepted (owner request, 2026-11-30)
- Date: 2026-11-30

## Context

The owner asked for shallow water that slows cars down and barn-like buildings you can drive
through — but not on the desert map. None of the three planned arenas (Desert Canyon, Scrapyard
Ring, Rooftop Helipad) fits a farm, so the owner chose a **fourth arena** (2026-11-30).

## Decision

1. **New arena `arena:prairie_farm`** (task T-016b, after T-016): 1970s Midwest farm in late
   afternoon light (`assets/look/farm_palette.tres`), red drive-through barns, shallow ponds,
   silos, a windmill, round hay bales, timber ranch fences. Same §7.1 contract as the others.
2. **Shallow water is a static hazard zone, not replicated state.** `WaterZone` (`Area3D`, layer
   `hazards`, mask `vehicles`; prefab `arenas/prefabs/water_pool.tscn`) calls
   `ChassisPhysics.set_in_water(on)`. While wading the chassis multiplies its top speed by
   `driving.water_speed_mult` and grip by `driving.water_grip_mult` and adds horizontal drag
   `driving.water_drag` (forces only, ADR 0002). All three keys are `sim` scope. Because the pond
   is static geometry in both worlds, Host and the Guest's prediction derive the same wet state;
   nothing is added to the snapshot. Splash VFX react to `in_water()` (presentation only).
3. **Drive-through buildings are plain static geometry** (`arenas/prefabs/barn.tscn`: box
   colliders for walls, gables, door headers, roof slopes and hay stacks, a 6 m lane between
   doors). No new rules; bots get waypoints through the doors (T-019).
4. Art comes from `tools/assets/farm_kit/` (scripted Blender, ADR 0016 item 6/7).
5. Water and barns are **not** used in Desert Canyon (owner: "not on the desert map").

## Consequences

- Four arenas instead of three (mission, game-design §7, roadmap `v0.3.0`); T-016b may move
  behind the Rooftop cut-line if the schedule slips.
- Any later surface zone (mud, oil, ice) follows the same pattern: static zone + chassis
  multipliers from `sim` tuning keys + a `test_loopback_<zone>.gd`.

## How to verify it still holds

- `tests/sim/test_water.gd` (crossing slows by > 20 %, capped top speed, recovery),
  `tests/sim/test_loopback_water.gd` (Guest prediction error through water: avg < 0.5 m,
  max < 1.5 m, Host/Guest wet windows agree), `tests/sim/test_barn.gd` (drive through, side wall
  blocks).
- Look: `./scripts/capture-scene.sh res://tests/capture/farm_drive.tscn farm.png --frames 215`.
