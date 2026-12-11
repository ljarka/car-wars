# T-041 Car detail budget + render-scale study

Owner: "Dlaczego ograniczyliśmy skomplikowanie modeli samochodów?" → phone A/B (every car 4x denser,
LODs off: prims 179k → 282k, ~+0.3 ms GPU, FPS unchanged) → "podnieś limit i sprawdź jaki wpływ na
wydajność będzie miało zmniejszenie rozdzielczości".

## Scope
1. Roster cars: triangle budget 16 000 → 50 000 (ADR 0016 item 7) and a material budget (20: the
   cars already use 14-18 surfaces, each one is a draw call plus a shadow draw).
2. Vehicle packs: new `packs.max_materials` (20) checked by `PackLoader` next to the triangle cap.
3. Phone study (not shipped): Warsaw FPS / GPU ms at render scale 1.0, 0.75 (Auto), 0.6, 0.5, and
   bilinear vs FSR 1 upscaling; findings in the CHANGELOG and a recommendation for the presets.

## Done when
- `./scripts/verify.sh` green incl. a pack material-cap test; phone numbers reported to the owner.
