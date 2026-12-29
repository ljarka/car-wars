## Arena palette resource (ADR 0016 item 1): the only per-arena look data. Sky, fog, sun and the
## surface colours that `world_surface.gdshader` and `ground_surface.gdshader` read through global shader uniforms
## (`look_surface_0..3`, `look_accent`, declared in `project.godot` `[shader_globals]`).
## Applied by `ArenaLook`. Public: the exported colours / numbers below.
class_name LookPalette
extends Resource

@export_group("Sky")
@export var sky_top: Color = Color(0.25, 0.45, 0.78)
@export var sky_horizon: Color = Color(0.85, 0.78, 0.68)
@export var ground_horizon: Color = Color(0.62, 0.5, 0.4)
@export var ground_bottom: Color = Color(0.25, 0.2, 0.16)
@export_group("Horizon panorama")
## Painted skyline drawn by `look_sky.gdshader` (T-038); null = plain sky.
@export var skyline: Texture2D
## Elevation (degrees) of the panorama's bottom row: about -1 at ground level, lower on a roof.
@export var skyline_base_deg: float = -1.0
## Degrees covered by the panorama's height (45 keeps square pixels for a 4096 x 512 image).
@export var skyline_span_deg: float = 45.0
@export var skyline_turn: float = 0.0
@export var skyline_haze: float = 0.15
@export_group("Clouds")
## Painted cloud layer (T-040, `tools/assets/clouds/`); null = clear sky.
@export var clouds: Texture2D
## Texture repeats per unit of the projected cloud plane (bigger = smaller clouds).
@export var clouds_scale: float = 0.35
@export var clouds_opacity: float = 0.9
## Texture units per second the layer drifts (wind).
@export var clouds_drift: Vector2 = Vector2(0.004, 0.0015)
@export var clouds_lit: Color = Color(1.0, 1.0, 1.0)
@export var clouds_shade: Color = Color(0.62, 0.66, 0.74)
@export_group("Sun")
@export var sun_color: Color = Color(1.0, 0.93, 0.8)
@export var sun_energy: float = 1.2
@export var sun_elevation_deg: float = 48.0
@export var sun_azimuth_deg: float = 35.0
@export var ambient_energy: float = 0.9
@export_group("Fog")
@export var fog_color: Color = Color(0.85, 0.76, 0.66)
@export var fog_density: float = 0.004
@export var fog_height: float = 2.0
@export var fog_height_density: float = 0.05
@export_group("Surfaces")
## 0 ground, 1 concrete / walls, 2 rock, 3 metal; accent = stripes, pads, ramps.
@export var surface_0: Color = Color(0.72, 0.58, 0.42)
@export var surface_1: Color = Color(0.72, 0.7, 0.66)
@export var surface_2: Color = Color(0.68, 0.45, 0.3)
@export var surface_3: Color = Color(0.36, 0.4, 0.48)
@export var accent: Color = Color(1.0, 0.62, 0.12)
## Close-up picture of the ground (`ground_detail.png`), weights that add up to 1:
## x soil with pebbles, y grass, z concrete.
@export var ground_detail: Vector3 = Vector3(1.0, 0.0, 0.0)
@export_group("Wheels")
## Colour of the dust (or snow) the tyres kick up (`CarVfx`); > 1 brightens the grey smoke sprite to white.
@export var dust_tint: Color = Color(0.82, 0.58, 0.4)
