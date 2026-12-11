# 0016 — Visual Identity: Shared Look, Juice Budget & an Owner-Approved Look Target

- Status: Accepted (amends 0003; revised 2026-11-29: owner allows scripted Blender and local Mac tools)
- Date: 2026-11-29

## Context

CC0 low-poly kits plus primitive terrain (ADR 0003) give a working game quickly, but left alone they
read as a prototype: flat default lighting, untextured boxes, particle quads, default UI theme. The
mission asks for a game that impresses. Agents can see their own captures (ADR 0007) but have no
taste reference to compare against, and three arenas, four cars and all menus would each invent
their own look. What separates "prototype" from "game" here is mostly light, materials, motion and
UI consistency — all plain-text assets an agent can write once and reuse.

## Decision

1. **One shared look, defined once in `game/assets/look/`** and used by every arena and screen:
   - `world_environment_base.tres` — sky (gradient or CC0 HDRI), depth + height fog, glow, filmic
     tonemapping, mild colour adjustments. Arenas only override a small **palette resource**
     (`<arena>_palette.tres`: sky/fog/sun colours, 3–4 surface colours + one accent). No arena
     ships with default-grey lighting.
   - `world_surface.gdshader` — one terrain/prop shader: triplanar CC0 texture, height gradient,
     noise variation, palette-driven, so primitive mesas, ramps and walls read as rock / concrete /
     metal instead of boxes. Cheap enough for the `mobile` renderer (no screen-space effects).
   - Contact grounding without SSAO: blob shadow under cars and large props, one shadowed
     directional light; fake rim/fresnel term on vehicles so they pop from the background.
2. **Juice budget (required, not optional polish).** Particles use flipbook textures (CC0 particle
   packs), never bare quads. Each of these exists by `v0.2.0`: tyre dust and skid marks, exhaust
   flames on Boost, brake lights, projectile trails, muzzle flashes, layered explosion (flash →
   fireball → smoke → debris → scorch decal), hit-stop (`≤ 80 ms`, real time) on heavy hits, screen
   flash, trauma shake, Boost FOV kick. All respect the `Low` quality preset and the performance
   budget (≈ ≤ 150 draw calls, 60 FPS on the target phones).
3. **Asset sources stay CC0 but are not limited to Kenney:** Quaternius, KayKit and Poly Pizza
   (CC0 models), Poly Haven and ambientCG (CC0 textures / HDRIs) may be added when a kit piece
   looks better than a primitive. Every pack is listed in `LICENSE-ASSETS.md` (ADR 0003) and must
   match the low-poly, flat-shaded style. **Terrain features prefer kit meshes over primitives**
   wherever a fitting piece exists; primitives remain for collision.
4. **UI identity:** one `game/ui/theme/carwars_theme.tres` (one OFL display font + one OFL text
   font, button/panel styleboxes, palette shared with the HUD), CC0 icon set, short real-time
   transitions. No screen uses the default Godot theme.
5. **Look target + owner gate (T-007c).** Before any arena, roster car or menu is built, one
   look-dev task produces a finished corner of the sandbox with the shared environment, surface
   shader, a car with full juice, a barrel explosion and a themed HUD sample. Its captures are
   committed as **`docs/screenshots/look-target/*.png`** after the **owner approves them** (expect
   2–3 feedback rounds). From then on every visual task compares its own `capture-scene.sh` PNGs
   with the look target and names the differences in its hand-off note; a scene that does not use
   the shared environment, shader and theme is not done.
6. **Local authoring tools are allowed (owner decision, 2026-11-29).** Scripted Blender
   (`blender --background --python`) and any other tool that runs on the owner's Mac Studio
   (image/texture processing, mesh tools, local generators) may be used to **make assets** —
   rocks, mesas, ramps, containers, arena set pieces, vehicle add-ons (scoop, missile rack),
   textures, decals, flipbooks, skies. This lifts the "zero Blender" rule of ADR 0003. Rules:
   - **Scripts are the source, outputs are committed.** Every generated asset has a committed,
     deterministic generator under `tools/assets/<name>/` (fixed seeds, pinned tool version noted
     in `tools/assets/README.md`), run through `./scripts/build-assets.sh [name]`; the resulting
     `.glb` / `.png` / `.ogg` goes into `game/assets/generated/` with its `.import` file. No
     hand-edited binary without a script that reproduces it.
   - **CI and `verify.sh` never need these tools:** they only consume the committed outputs.
     `build-assets.sh` is a local (macOS) step, like `capture-scene.sh`.
   - Generated meshes keep the low-poly, flat-shaded style and a triangle budget (set in T-007c);
     gameplay collision stays primitive shapes or import-generated simple hulls — never inline
     hulls in `.tscn` (ADR 0008 blob rule).
   - Own generated assets are released as CC0 and listed in `LICENSE-ASSETS.md` with their
     generator path. A tool or model whose output licence is unclear is not used.
   - The agent inspects every generated asset with `capture-scene.sh` (turntable capture) before
     committing it.
7. **Art direction — modern remake of 1970s desert car combat (owner feedback, look round 2,
   2026-11-30).** The owner found round 1 "not professional" and asked for the feel of a classic
   late-90s 70s-themed car-combat game remade with today's graphics (like a remake that keeps the
   mood but looks new). Hence: American Southwest at golden hour (warm low sun, cream-to-blue sky,
   stratified red-rock mesas, cracked hardpan), 1970s Americana dressing (corrugated fences,
   rusty tanks, timber ramps, roadside gas station, billboards, telegraph poles, saguaros) and
   original 1970s-inspired cars (muscle car first). **No copying** of any existing game's cars,
   characters, levels or logos — genre and era only. Style rule changes from "low-poly,
   flat-shaded" to **stylized modern**: bevelled edges, smooth shading with crisp feature lines,
   PBR-lite materials (clear-coat paint, chrome, glass, rust, timber). Triangle budgets: car
   ≤ 50 000 (body + 4 wheels) and ≤ 20 materials (raised from 16 000 on 2026-12-11, T-041: on the
   owner's phone every car 4x denser with LODs off cost ~0.3 ms GPU and no FPS; materials, i.e.
   draw calls + shadow draws, are what costs), prop ≤ 8 000, set piece / formation ≤ 14 000 (still checked by the
   generators). Roster cars come from `tools/assets/roster/`, arena pieces from
   `tools/assets/arena_kit/`.
8. **Still not used:** a paid, single-style asset pack (everything shipped stays CC0 or our own).

## Consequences

- The game has one recognisable look from `v0.1.0`; arenas differ by palette and layout, not by
  quality.
- One extra task and an owner approval round early — far cheaper than re-skinning three arenas,
  four cars and all menus later.
- Taste remains the owner's job: agents can match a reference, they cannot originate one reliably.

## How to verify it still holds

- `check-boundaries.sh`: every file under `game/assets/generated/` has a generator directory in
  `tools/assets/` and an entry in `LICENSE-ASSETS.md`.

- `check-boundaries.sh`: every arena scene references `world_environment_base.tres` and a palette
  resource; no `.tscn` under `game/ui/` lacks the shared theme; no `GPUParticles3D` material
  without a texture.
- `docs/screenshots/look-target/` exists and visual tasks' hand-off notes reference it.
- T-025 on-device check: 60 FPS with the full look on the target phones, `Low` preset fallback works.
