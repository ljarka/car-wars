# T-044 Ibiza ST pack v10: T-043 detail on the real-car pack

Owner: "Powinniśmy też wprowadzić te zmiany w Ibiza ST". The pack converter lives outside the repo
(`~/car-wars-server/tools/convert_seat_ibiza_st.py`, `ibiza_underbody.py`); v9 had to cut the
852k-triangle source to 59.7k (body 10 %, chrome 3 %, no interior, no wipers).

## Scope
1. Game: `packs.max_triangles` 60 000 → 150 000 (T-041 phone test: +100k triangles ≈ 0.3 ms GPU).
2. Converter v10: keep interior, wipers and brake calipers; lighter decimation (≈134k); tinted
   see-through glass; FWD underside (subframe, oil pan, gearbox, drive shafts, exhaust with
   catalyst and silencer, fuel tank, torsion beam, sills, ribs, spare-wheel well); baked AO in
   vertex colours (`_ao_bake.py` from this repo). ≤ 20 materials, ≤ 10 MB.
3. `tests/capture/car_closeup.tscn` can show a pack (`CW_PACK_DIR`) through `PackLoader`.
4. Deploy v10 to the owner's server only after a release whose limits accept it.

## Done when
- `./scripts/verify.sh` green; Ibiza v10 loads through `PackLoader` with 0 problems; phone FPS checked.
