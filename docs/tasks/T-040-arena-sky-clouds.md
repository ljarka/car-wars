# T-040 Arena skies: painted clouds + per-arena sky colours

Owner: "A co można zrobić z niebem na tych arenach?" → painted cloud layer, slow drift, better sky
colours; Warsaw first with a before/after, then the other arenas.

## Scope
1. `tools/assets/clouds/generate.gd` (Godot, headless): deterministic tileable cloud textures per
   arena (density + fake top lighting) into `game/assets/generated/clouds/` (VRAM + mipmaps).
2. `look_sky.gdshader`: cloud plane projected over the sky (shrinks to the horizon, fades into the
   haze), tinted by the sun, drifting through a `look_time` global shader uniform (not `TIME`, so
   the radiance cubemap is not re-rendered every frame). Left out of the cubemap pass.
3. `LookPalette`: `clouds`, cover / opacity / scale / drift / colours; softer zenith and a lighter
   horizon per arena.
4. Phone A/B: the cloud layer must stay within FPS noise.

## Done when
- `./scripts/verify.sh` green, a test that each arena palette sets a cloud texture on the sky,
  `warsaw_preview` shows clouds; phone FPS unchanged.
