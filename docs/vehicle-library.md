# Vehicle Library — hosting the catalog (owner guide)

Downloadable cars (ADR 0023, T-027b) come only from a catalog you host. The game reads one URL:
typed in the game (Garage → VEHICLE LIBRARY → SERVER, T-027d), else `car_wars/vehicle_library_url`
in `game/project.godot` (both empty = the library says "not set up yet").

## 1. Prepare a pack

One folder per car, folder name = `id`:

```
packs-src/dune_buggy/
  manifest.json   # format 1 — see game/vehicles/pack/pack_manifest.gd
  model.glb       # binary glTF, embedded textures, nose along +Z (or set "model_forward": "-z")
  thumb.png       # optional, ~320x200 PNG, max 1 MB; without it the build renders the real
                  # model (tools/vehicle_packs/render_thumb.py, needs Pillow - the Docker image has it)
```

`manifest.json` example (physics = the 13 `vehicles.<id>.*` fields, same ranges as the roster):

```json
{"format": 1, "id": "dune_buggy", "name": "Dune Buggy", "version": 1, "base": "bruiser",
 "chassis": "car", "special": "spc:bass_quake", "charges": 2, "model": "model.glb",
 "model_forward": "+z", "physics": {"max_speed": 31.0, "mass_kg": 1400.0, "...": "..."}}
```

Model conventions (all optional; missing ones fall back to the base car, ADR 0023): `body` mesh
(+ `wheel-front-left` / `-right`, `wheel-back-left` / `-right` nodes, origin on the axle, spin and
steer), surface materials on `body`: `paint` (takes the P1/P2 colour), `taillight` (glows on
braking), `reverse_light` (the car's own reverse-light glass, glows white while reversing — without
it the game adds two small white box lenses at the rear centre, T-030), `turn_signal_left` /
`turn_signal_right` (amber, blink on the side the car steers to, T-031; driver's left / right).
Weapon mounts: empty nodes `mount_hood`, `mount_roof`, `mount_trunk`, `mount_left`, `mount_right`
place the base car's mount markers exactly (Sky Mortar + mines use `TrunkMount`, homing missile
`RoofMount`); missing ones are mapped from the base car's bounds.

Limits (`packs.*` in `game/config/default_tuning.json`): model ≤ 14 MB, ≤ 200 000 triangles, ≤ 20 materials,
textures ≤ 2048 px, download ≤ 18 MB. `spc:compactor` only on a `crusher` base.

## 2. Build

```
python3 tools/vehicle_packs/build_catalog.py packs-src/ out/
```

Any problem fails the build (nothing is written to `catalog.json`). Output: `out/catalog.json`,
`out/packs/<id>-v<version>.zip`, `out/thumbs/<id>.png`. To update a car, raise its `version`.

## 3. Host

Upload the whole `out/` folder anywhere that serves static files over HTTPS, e.g. a public GitHub
repo (`raw.githubusercontent.com/<user>/<repo>/main/catalog.json`) or GitHub Pages. Urls inside
the catalog are relative, so the folder can move. Set the URL in `game/project.godot`:

```
[car_wars]
vehicle_library_url="https://<host>/catalog.json"
```

## Own server (Docker, like picfort-server)

`tools/vehicle_packs/server/` (Dockerfile, `server.py`, `docker-compose.yml`, `example.env`):

```
mkdir ~/car-wars-server && cd ~/car-wars-server
cp ~/car-wars/tools/vehicle_packs/server/docker-compose.yml .
cp ~/car-wars/tools/vehicle_packs/server/example.env .env   # set CARWARS_API_KEY
docker compose up -d --build                               # restart: always
```

Cars go to `data/packs-src/<id>/`; the server rebuilds `data/public/` (same `build_catalog.py`)
at start and on the next catalog request after `packs-src/` changes. A broken pack fails the
build and the last good catalog stays online (`docker compose logs -f` shows why). Only
`catalog.json`, `packs/*.zip`, `thumbs/*.png` are served; with `CARWARS_API_KEY` set, everything
needs the key (401 otherwise). After changing the repo code: `docker compose up -d --build`.

## Which game sees which car (T-052)

The game sends its pack caps with every library request (`X-CarWars-Pack-Caps: triangles=…;
glb_mb=…; materials=…; texture_px=…; download_mb=…`). The Docker server's `/catalog.json` lists
only the packs within them; a request without the header is a game up to 1.8.0 (60 000 triangles,
8 MB model). So a pack too big for older games stays invisible to them instead of failing to
install. Static hosts cannot filter: there the game itself marks such entries "update the game".
`GAME_CAPS` in `build_catalog.py` holds the caps per release: add a row when a release changes
`packs.*`. The admin panel shows for each car the first game version that can load it.

## Admin panel (T-051)

With `CARWARS_ADMIN_KEY` in `.env` the server has a panel at `http://<server>:8765/admin`: a login
form on the page asks for that key (it is not the game's `CARWARS_API_KEY`), then a session cookie
keeps you in for 7 days or until **Wyloguj** / a server restart; 5 wrong passwords lock the address
out for 15 minutes. It lists the cars
**in the catalog** (`data/packs-src/`) and **waiting** (`data/staging/`: invisible to players, e.g.
a pack too big for the released game) with picture, version, triangles, size and the build's
problems. A car opens a 3D view (drag to turn, wheel to zoom) with its data and buttons:

- **Opublikuj** (waiting -> catalog; refused while the car has problems or its version is not higher
  than the published one, the old published copy goes to the trash),
- **Wycofaj do czekających**, **Usuń** (to `data/trash/<area>-<id>-v<version>-<time>/`, never erased),
- **Ustaw ten widok jako zdjęcie** (the current 3D frame becomes the pack's `thumb.png`).

**Wgraj auto** uploads a `model.glb` into waiting: a new id takes name, base car (its physics) and
special; an existing id keeps its manifest and gets version + 1. The catalog rebuilds after every
change. The 3D view loads `model-viewer` from `ajax.googleapis.com` (the browser needs internet).
Tests: `cd tools/vehicle_packs/server && python3 -m unittest test_admin_store test_admin_auth`.

## In the game: URL + API key (T-027d)

Garage → VEHICLE LIBRARY → **SERVER**: type the server address — `192.168.0.10:8765` is enough
(the game adds `http://` and `/catalog.json`; a full `https://…/catalog.json` also works) — and an
optional API key, SAVE (the catalog reloads). Stored in the app-private `user://vehicle_library.cfg`;
it wins over the URL in `project.godot`. An empty URL goes back to the built-in one.

With a key set, every library request (catalog, zips, thumbnails) carries both
`Authorization: Bearer <key>` and `X-API-Key: <key>` — only when it goes to the catalog's own
scheme + host + port, so keep pack urls relative. The server may check either header; HTTP 401 or
403 on the catalog shows "the library rejected the API key". Static hosts (GitHub Pages) ignore the
key; it is useful for a private server (e.g. nginx `if ($http_x_api_key != "...") { return 401; }`).

## Testing without hosting

`cd out && python3 -m http.server 8765`, then in a **debug** build point the game at it:
`adb shell "run-as io.carwars.game.debug sh -c 'echo http://10.0.2.2:8765/catalog.json > files/vehicle_library_url.txt'"`
(`10.0.2.2` = the Mac from the Android emulator; use the Mac's LAN IP from a phone).
