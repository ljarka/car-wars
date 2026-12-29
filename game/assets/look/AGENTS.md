# game/assets/look

## Scope
Shared visual identity (ADR 0016 item 1): base environment, per-arena `LookPalette` resources,
`ArenaLook` controller, `world_surface.gdshader`, surface materials, and car `BlobShadow`.

## Files
- `world_environment_base.tres` — shared sky, fog, glow, filmic tonemapping.
- `look_palette.gd` (`LookPalette`) + `sandbox_palette.tres`, `sandbox_palette_low_sun.tres`.
- `arena_look.gd` (`ArenaLook`) — duplicates base env, applies palette, sets `look_*` shader
  globals, toggles sun shadow & glow on `vfx.sun_shadows` / `vfx.glow` (Settings → Graphics, T-068);
  phones: one shadow cascade over 55 m.
- `world_surface.gdshader` + `surface_{metal,rock,ramp,accent}.tres`.
- `ground_surface.gdshader` + `surface_{ground,grass,concrete}.tres` (T-064) — close-up detail from `ground_detail.png`; `LookPalette.ground_detail` = the arena's mix.
- `farm_palette.tres` — Prairie Farm (ADR 0017): late-afternoon sky, grass/dirt ground.
- `scrapyard_palette.tres`, `rooftop_palette.tres` — Scrapyard Ring (hazy industrial) & Rooftop Helipad (dusk skyline, T-016).
- `water_surface.gdshader` + `water_surface.tres` — shallow pond (scrolling-noise ripples, fresnel
  sky tint, UV.x edge fade; no depth/screen textures).
- `frost_palette.tres`, `surface_snow.tres`, `ice_surface.gdshader` + `.tres` — Frost Pass (T-057); `LookPalette.dust_tint` colours tyre dust.
- Paradise Island (T-060): `island_palette.tres`, `ocean.gdshader` (depth colour + foam from the height map, no
  screen textures), `island_ground`, `island_rock`, `foliage_wind` (UV.x = sway), `waterfall`, `seagull` shaders, `driftwood.tres`.
- `road_surface.gdshader` — weathered dirt/asphalt road strips (ragged edges, worn holes, cracks, ruts).
- `oil_slick.gdshader` (T-049) — `OilSlick` puddle: glossy black, rainbow edge sheen, soft edge (UV.x = radius).
- `look_sky.gdshader` (T-038) — arena sky: procedural gradient + sun glow + painted horizon panorama
  (`LookPalette.skyline`, `generated/skyline/*_skyline.png`; Warsaw: `generated/skyline_warsaw/`, T-046), not in the radiance pass. World
  surfaces multiply by baked vertex-colour AO (`world_surface.gdshader`, T-038).
- `blob_shadow.tscn` + `contact_shadow.gd` (`ContactShadow`) + `contact_shadow.gdshader` (T-069) —
  contact shadow under a car: one unlit quad laid on the ground by rays (never a `Decal`, which
  would switch the whole ground mesh to the costlier decal shader).

## Public API
- `ArenaLook`: `@export var base_environment: Environment`, `@export var palette: LookPalette`,
  `apply(p: LookPalette)`, `environment`, `sun`, `globals`.
- `LookPalette`: sky/fog/sun/surface_0..3/accent colour properties.
- `ContactShadow`: `floor_node: Node3D` (optional collisionless floor), `strength() -> float`.

## Tests
- `tests/unit/test_look_vfx.gd::test_arena_look_sets_palette_globals_and_low_preset`.
- `tests/unit/test_contact_shadow.gd`.
