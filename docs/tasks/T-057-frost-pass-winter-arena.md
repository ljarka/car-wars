# T-057 — *Frost Pass*: winter mountain arena with a frozen lake

- **Status:** done (Claude Code, 2026-12-24; waiting for owner: phone FPS and ice feel check)
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (§7.1, §7.2), `game/arenas/AGENTS.md`, `game/sim/props/AGENTS.md`, `game/assets/look/AGENTS.md`, `tools/assets/README.md`
- **Touch ONLY:** `game/arenas/`, `game/sim/props/ice_zone.gd`, `game/sim/chassis/`, `game/sim/vfx/`, `game/assets/look/`, `tools/assets/alpine_kit/`, `tools/assets/skyline/`, `game/tests/` (+ shared files)

## Goal
Owner: "nowa arena - zimowa w górach. Dużo śniegu, góry w tle, klimat górski", with a train now and
then (T-058). A sunny, freezing alpine pass: snow almost as grippy as normal ground, really
slippery only on the frozen lake, a railway through the middle. Built in (not a pack), so 2P works.

## Requirements
1. `arena:frost_pass` per game-design §7.1: 164 x 164 m, point-symmetric, `layout.json` written by
   `tools/assets/alpine_kit/make_layout.py`.
2. Railway along the X axis (Z = 0) from the west to the east tunnel, flush with the ground;
   Golden Crate on the track in the middle of the lake; two bridges over the track.
3. Frozen lake (`ice_zone.tscn`, `IceZone`): grip and traction drop while on it
   (`driving.ice_grip_mult`, `driving.ice_traction_mult`, `sim`), derived per peer like `WaterZone`.
4. Own assets (Blender, CC0): snowy pines, chalet, station, tunnel portal, snow banks, track,
   crossing sign, rocks, snowman; painted alpine panorama; light snowfall; white wheel dust.
5. Bot graph through the crossings and over the bridges; every edge drivable; stuck audit.

## Done when
- Sim tests: contract, every waypoint edge, ice slide vs. snow, Guest prediction over ice, bot audit.
- Captures inspected; Arena Select thumbnail and README refreshed; `./scripts/verify.sh` green.
