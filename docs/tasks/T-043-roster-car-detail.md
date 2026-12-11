# T-043 Roster cars: more detail, realistic underside

Owner after T-041/T-042 (budget 50k triangles, 20 materials): "Tak, zrób to na wszystkich.
Dodatkowo spód samochodu powinien wyglądać bardziej realistycznie. Teraz to po prostu płaska
powierzchnia."

## Scope (all five roster cars, `tools/assets/roster/`)
1. Smoother body: rounder cross-section (shoulders, rocker) on the same envelope, so wheel arches,
   mounts and markers keep their places.
2. Underside: dark underbody instead of a flat painted floor, frame rails, cross-members,
   transmission tunnel, oil pan, gearbox, drive shaft, exhaust with muffler, fuel tank.
3. Baked ambient occlusion (contact shadows in arches, under bumpers, around details).
4. Wheels: rounder tyres and rims, brake discs behind the spokes.
5. Paint clear coat in game (`prototype_visual.gd`).
6. Tinted glass with a dark interior shell, seats and a steering wheel where there is a cabin.
7. `tests/capture/car_closeup.tscn` (front / rear / side / top / under) for before/after; phone
   FPS check; budgets stay ≤ 50 000 triangles and ≤ 20 materials.

## Done when
- `./scripts/verify.sh` green, every car under budget, before/after page, phone FPS unchanged.
