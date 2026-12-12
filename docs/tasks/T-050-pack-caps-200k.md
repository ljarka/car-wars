# T-050 — Vehicle packs: 200k-triangle / 14 MB caps, Ibiza ST v13 with smooth panels

- **Status:** done (Claude Code, 2026-12-12)
- **Read first (context budget):** `game/vehicles/pack/pack_loader.gd`, `game/config/default_tuning.json`
- **Touch ONLY:** `game/config/`, `game/tests/`, `tools/vehicle_packs/`, docs

## Goal
Owner, on the Ibiza ST roof and doors: "z tyłu samochodu seat ibiza na dachu światło załamuje
się nierówno widać trójkąty", then "Zwiększmy limit trójkątów najpierw i poprawmy", then "Myślałem bardziej o 200 tys". Decimated
paint panels facet in highlights. Raise `packs.max_triangles` 150 000 -> 200 000 and
`packs.max_glb_mb` 10 -> 14 (`max_download_mb` 16 -> 18) so the converter (outside the repo,
`~/car-wars-server/tools/convert_seat_ibiza_st.py`) can keep the paint panels denser.

## Done when
- `./scripts/verify.sh` green; Ibiza v13 loads through `PackLoader` with 0 problems and its
  roof / door highlights show no triangles in a capture. v13 waits in `data/staging/` until a
  release with these caps.
