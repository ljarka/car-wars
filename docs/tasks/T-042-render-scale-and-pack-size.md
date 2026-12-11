# T-042 Auto render scale 0.6, pack model limit 10 MB

Owner after the T-041 study: "60% jest ok. Możemy na to zmienić. Poza tym podnieś limit
pojedynczego modelu samochodu do 10MB."

## Scope
1. `rendering/scaling_3d/scale.android` 0.75 → 0.6 (Auto preset); Low 0.6 → 0.5 (it also drops
   shadows and glow); High stays 0.9.
2. `packs.max_glb_mb` 8 → 10 (docs/vehicle-library.md).

## Done when
- `./scripts/verify.sh` green; the quality preset test covers the new Low scale.
