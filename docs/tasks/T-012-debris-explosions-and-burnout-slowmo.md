# T-012 — Debris Explosions, Progressive Hull Damage & `SlowMoDirector`

- **Status:** done (2026-12-02) — `waiting for owner:` phone feel check (KO slow-mo length, smoke/fire readability)
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (§3, §4.2, §4.3), [ADR 0002](../decisions/0002-arcade-raycast-rigidbody-physics.md) (item 3), [ADR 0015](../decisions/0015-authority-and-sim-events-from-day-one.md), `game/sim/AGENTS.md`
- **Touch ONLY:** `game/sim/damage_vfx.gd`, `game/sim/wreck.gd`, `game/sim/audio_director.gd` (impact/explosion SFX), `game/sim/slow_mo_director.gd`, `game/sim/vfx/`, `game/sim/vfx_prewarm.gd`, `game/tests/sim/test_slow_mo_and_damage.gd`, `game/tests/sim/test_loopback_slowmo_damage.gd`, shared files

## Goal
Multi-stage explosions, flying debris, progressive smoke/fire hull states, and the
`TuningConfig`-driven `SlowMoDirector` with hard restore guarantees.

## Requirements
1. Presentation on top of the T-010 `damage_hull.gd` (HP logic is **not** changed here), driven only
   by `hit_confirmed` / replicated HP so a Guest shows the same: `damage_vfx.gd` — `100 ms` white
   hit-flash, `≤ 60%` grey smoke/sparks, `≤ 30%` black smoke + flames; `wreck.gd` — `0 HP` Total
   Wreck: blackened chassis + **4 detached wheels + 3–5 primitive scrap pieces** on the `debris`
   layer (pooled, despawn after `4 s`). Impact / explosion / KO SFX in `audio_director.gd`.
2. Pooled multi-stage explosion scene (`OmniLight3D` flash, shockwave ring, fireball + smoke
   `GPUParticles3D`), particle counts halved in the `Low` preset; all VFX react to `sim_event` only.
3. `vfx_prewarm.gd`: spawns every explosion/smoke/fire/slow-mo material off-screen for a few frames
   at arena load (first-KO hitch guard).
4. `SlowMoDirector` **autoload** on **real time**: KO `slowmo.ko_*` (always, overrides) and Heavy
   Impact `slowmo.impact_*` for all §4.3 triggers with `slowmo.cooldown_ms`; `request(reason,
   focus_pos)` (authority-guarded, emits `slow_mo_trigger`); exposes `current_time_scale_percent()`
   for snapshots (snapshot writer/reader for `time_scale_percent`); on Guest only applies the
   snapshot value; `PROCESS_MODE_ALWAYS`; restores `1.0` on scene change, pause, disconnect, round
   **reset**, `_exit_tree` (a KO Takedown is never cut short by its own round end); never sets `0`. Drives camera framing and `HapticsDirector`
   rumble.
5. Tests: thresholds, cooldown, KO override, restoration in every exit path (incl. pause/resume,
   disconnect/reconnect, and freeing the scene mid-slow-mo), real-time tweens unaffected by
   `time_scale`; loopback — Guest `Engine.time_scale` follows the snapshot field and returns to
   `1.0`.

## Done when
- `./scripts/verify.sh` green; slow-mo duration & scale are live-tunable in `TUNE`; captures of the
  three damage states and a mid-explosion frame (`capture-scene.sh`) inspected — this is the
  game's signature moment, it has to look good.
