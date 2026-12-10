# T-038 — Arena look: baked AO + painted horizon panoramas (all arenas), new thumbnails, v1.8.0

- **Status:** in progress (Claude Code, 2026-12-10)
- **Read first (context budget):** `game/assets/look/AGENTS.md`, `tools/assets/_ao_bake.py`, `tools/assets/skyline/generate.gd`, `tools/assets/warsaw_kit/generate.py`
- **Touch ONLY:** `tools/assets/`, `game/assets/generated/`, `game/assets/look/`, `game/arenas/`, `game/tests/`, `README.md`, `docs/screenshots/`, docs

## Goal
Owner: "Czy w Godot jesteśmy w stanie uzyskać lepszą grafikę?" → tried on Warsaw with a
before/after comparison, then (2026-12-11) "Zrób takie usprawnienia dla wszystkich aren …
zaktualizuj obrazki aren w grze, README w github, screenshoty i wydaj nową wersję. Przeprowadź
szczegółowe testy na telefonie. Poszukuj błędów i problemów z wydajnością".
`LightmapGI` cannot be baked from a script and the arenas are assembled at runtime, so AO is
baked in Blender; the horizon is painted into the sky shader (a geometry ring cost ~10 FPS on
the owner's phone: discard over most of the sky; the sky pass is free).

## Requirements
1. `tools/assets/_ao_bake.py`: colour x AO (+ optional weathering) textures for buildings that keep
   their materials (Warsaw blocks / tower / school / car park, farm barn + silo, desert gas
   station, tank, billboard); vertex-colour AO for rock formations (`world_surface.gdshader`
   multiplies by `COLOR`). Baked textures imported VRAM-compressed with mipmaps.
2. `look_sky.gdshader` + `LookPalette.skyline*`: one generated panorama per arena
   (`tools/assets/skyline/`), excluded from the radiance pass.
3. Before/after captures; A/B FPS on the owner's phone; new arena thumbnails, README screenshots
   and README text; phone test pass over every arena (errors, FPS); release `v1.8.0`.

## Done when
- `./scripts/verify.sh` green; FPS within noise of the previous build on the phone; released.
