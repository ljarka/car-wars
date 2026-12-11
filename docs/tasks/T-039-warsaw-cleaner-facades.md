# T-039 Warsaw facades: lighter weathering

Owner feedback on v1.8.0: the Warsaw block facades look too dirty (T-038 baked rain streaks and the
dark street band).

## Scope
1. `_ao_bake.py`: `grime_strength` (0 = clean, 1 = the T-038 mask) and the Warsaw kit bakes its
   blocks / school / car park with a much lighter mask and slightly softer AO.
2. Regenerate the Warsaw kit, refresh the Warsaw arena thumbnail and README screenshot if it shows
   the blocks. Farm / arena kit bakes unchanged.

## Done when
- `./scripts/verify.sh` green; `warsaw_preview` `blocks` / `street` show clean facades with only a
  faint streak and contact shadow.
