# T-007c — Look-Dev Slice: Shared Environment, Surface Shader, Juice & Look Target (Owner Gate)

- **Status:** in progress — look round 2 (owner feedback 2026-11-30: "not professional; make it a modern remake of 1970s desert car combat", ADR 0016 item 7). Done: all 5 roster cars (`tools/assets/roster/`), arena kit (`tools/assets/arena_kit/`), golden-hour palette, strata + hardpan shader. Also done: weapon crate + drop pad, retro 1970s UI theme (Righteous font, skewed warm panels), sandy dust. Captures for approval: `.captures/r2_*.png`. Remaining: on-device FPS check (T-025), owner approval → copy approved PNGs to `docs/screenshots/look-target/`. Round-1 hand-over captures: `.captures/look_*.png` + `.captures/cars_showcase.png` — **completes `v0.1.0` Obtainium Playtest Milestone!**
- **Read first (context budget):** [ADR 0016](../decisions/0016-visual-identity-and-look-dev-gate.md), [ADR 0003](../decisions/0003-cc0-glb-and-audio-kits.md), [specs/game-design.md](../../specs/game-design.md) (§4.2, §7, §10), `game/assets/AGENTS.md`, `game/arenas/AGENTS.md` (sandbox), `game/sim/chassis/AGENTS.md`
- **Touch ONLY:** `game/assets/look/` (`world_environment_base.tres`, `sandbox_palette.tres`, `world_surface.gdshader`, `blob_shadow.*`, `AGENTS.md`), `game/assets/` (new CC0 textures / particle flipbooks / fonts / icons + `LICENSE-ASSETS.md`), `game/assets/generated/`, `tools/assets/`, `scripts/build-assets.sh`, `game/sim/vfx/` (dust, skid marks, exhaust flame, explosion sample), `game/ui/theme/carwars_theme.tres`, `game/arenas/sandbox/` (apply the look), `game/vehicles/prototype/` (rim term, brake lights), `scripts/check-boundaries.sh` (ADR 0016 checks), `docs/screenshots/look-target/`, shared files (`camera.*`, `vfx.*` local tuning keys)

## Goal
Decide what Car Wars looks like **once**, on one small scene, with the owner's approval — before
three arenas, four cars and every menu are built in that style.

## Requirements
1. Shared look (ADR 0016 item 1): `world_environment_base.tres` + `sandbox_palette.tres`,
   `world_surface.gdshader` (triplanar CC0 texture, height gradient, noise, palette colours)
   applied to the sandbox ground, walls, ramps and pillars; blob shadows; vehicle rim term.
2. Juice on the prototype car (item 2): tyre dust, skid marks on brake/drift, Boost exhaust flames
   + FOV kick, brake lights; one layered barrel-style explosion (flash → fireball → smoke → debris
   → scorch decal) triggerable from the sandbox bar; flipbook particle textures only; `Low` preset
   variant of each effect.
3. `carwars_theme.tres` (OFL fonts, styleboxes, palette) applied to the `DBG` overlay, the `TUNE`
   panel and one sample HUD strip (HP bar + weapon card mock-up).
4. Any CC0 pack added is listed in `LICENSE-ASSETS.md`; prefer kit meshes over primitives where a
   fitting piece exists (item 3). **Asset pipeline (item 6):** `scripts/build-assets.sh` +
   `tools/assets/README.md` (pinned Blender version, how to run) and the first generated set —
   a rock/mesa, a ramp and a wall segment from a seeded `blender --background --python` script
   into `game/assets/generated/` — used in the sandbox; set the triangle budget here.
5. `check-boundaries.sh` gains the ADR 0016 checks (arena uses base environment + palette, UI
   scenes use the theme, particle materials have a texture).
6. Captures with `./scripts/capture-scene.sh`: wide sandbox view, chase-cam view while boosting,
   explosion mid-frame, low-sun variant of the palette, UI sample. Iterate until the agent itself
   cannot name an obvious "prototype" tell (flat grey, hard primitive edges, untextured particles,
   default font), then hand the PNGs to the owner.
7. On-device check on the debug APK: FPS with the full look and with `Low`.

## Done when
- `./scripts/verify.sh` green and the captures are handed over. **Owner gate
  (`waiting for owner: look approval`)**: the owner approves or gives feedback (expect 2–3
  rounds); approved PNGs are committed to `docs/screenshots/look-target/`. Report **ready to tag
  `v0.1.0`**. Netcode tasks (T-008a–T-009) may proceed while approval is pending; **no arena,
  roster car, HUD or menu task (T-012 VFX, T-014 → T-020) starts before the look target exists.**
