# T-045 Warsaw: grassy sledding hill by the basketball court

Owner: "W arenie warszawa obok boiska dodaj górkę taką obrośniętą trawą jak do zjeżdżania na
sankach średniej wielkości". A medium, smooth, grass-covered hill in the park beside the court.

## Scope
1. New terrain type `hill` in `LayoutSchema` / `ArenaBuilder`: a smooth rounded mound (procedural
   mesh, grass look, `HeightMapShape3D` collision on `world`), sized by `size` [x, height, z].
2. `make_layout.py` places one hill next to the basketball court, with grass tufts on it; trees,
   tufts and pads kept off its footprint; `layout.json` regenerated.
3. Drivable: slopes gentle enough to drive up and jump off the crest.

## Done when
- `./scripts/verify.sh` green; `warsaw_preview` view `hill` shows the mound; a car drives over it in
  a test.
