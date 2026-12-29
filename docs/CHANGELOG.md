# Car Wars — Changelog

Per-task hand-off notes, newest first (moved out of `docs/STATUS.md` on 2026-12-06).
Append a section here when a task or owner request is finished; `STATUS.md` keeps only the
current state. Release tags: `git tag`; commits: `git log --grep "T-XXX"`.

## T-069 Cheaper contact shadow under cars (2026-12-29)

- The soft patch under a car was a `Decal`. One that touches the ground switches the whole ground mesh to
  the renderer's decal shader, in every frame. It is now one unlit quad (`ContactShadow`) laid on the ground
  by four rays per car; same texture, size, darkness and fade in the air. Checked in the renderer: the
  ground draws with the plain shader now. Sun shadows are unchanged.
- Roads and the frozen lake draw before it (`render_priority` -1). In shallow sea water the patch now lies
  over the water, not under it.
- The garage turntable has no collision: `garage_screen.gd` hands it over as `floor_node`.
- Look: `docs/screenshots/t069/` (posed cars on a ramp and in the air: 165 pixels of 737,000 differ, by at
  most 10 of 255). Not checked: a real phone (FPS).

## T-068 Graphics settings (2026-12-27)

- Settings -> `Graphics` replaces the single quality row: preset (Auto / High / Low), resolution
  50-100 %, shadows, smooth edges (4x MSAA), glow, full effects. Applied and saved at once
  (`GraphicsOptions`, `ProfileStore.graphics`, `GraphicsPanel`). Changing one option shows "Custom".
- New local keys `vfx.sun_shadows`, `vfx.glow`; `vfx.low_quality` now only halves particles.
- The presets look as before; smooth edges are off in all of them. Not checked: a real phone (FPS cost of each option).

## Sound effects switch works (2026-12-27)

- Settings → Sound effects was only saved, nothing read it. All sounds except the music (engine, weapons,
  trains, surf, garage) now play on an `SFX` bus that the switch mutes, at once and after a restart.
- Players who had turned it off earlier will now really hear no effects. The music has its own switch.

## T-067 Combat feel (2026-12-27)

- Blasts shake the camera by distance and own hits by damage (`CombatShake`); before, only the sandbox demo
  did. Settings → Camera shake turns all shake off. Fireball starts 0.8 m lower, on the car.
- Own shots that land: bigger sparks, an X marker and a metal tick (CC0 Kenney). A red arc points to the attacker.
- Shots, hits and blasts of others are positioned (`CombatVoices`), no longer cut each other off; limiter on Master.
- KO: crack and torn metal over the bass boom, at normal pitch in slow-mo (the boom has little above 400 Hz).
- Bot fights before / after: blasts within 12 m that shook the camera 5 of 62 -> 33 of 33; clipped moments in
  about 50 s 23 -> 0. No new network field: co-op attackers are inferred from who fired what.
- Not checked: a real phone (loudness numbers come from a speaker model), frame rate.

## T-066 Compressed model textures (2026-12-27)

- 63 textures that Godot extracted from models (`compress/mode=0`: raw RGBA in GPU memory) now use
  VRAM compression (`mode=2`: ETC2 on phones). Godot's editor makes this switch when a texture is first
  drawn in it; a headless import never does. Import settings only: no picture, model or code changed.
- Texture memory in a battle, whole game, from the renderer: Frost Pass 136 -> 106 MB, Prairie Farm
  124 -> 103 MB (measured with S3TC, the desktop twin of ETC2 with the same size per pixel).
- Imported files grow from 14.0 to 16.7 MB, so expect the APK to grow by up to about 3 MB.
- Left as they are: palettes without mipmaps (`colormap.png`), clouds, sea and island maps, skylines, UI.
- `test_texture_compression.gd` fails when a new model texture is not compressed.
- Look: `docs/screenshots/t066/` (after = the ETC2 data). Not checked: a real phone (FPS, loading time).

## T-064 Vivid colours, sharp ground (2026-12-27)

- Haze: the height fog laid ~10 % (Farm, Desert) and ~5 % (Scrapyard) of pale colour over everything
  near the ground, also right in front of the camera. Now 1-2 %; sun, sky, ground and rock colours
  retuned per palette. Paradise Island keeps its T-062 look. Warsaw: haze and ground only, not captured (it is a pack).
- `ground_surface.gdshader` for `ground`, `grass`, `concrete`: one detail axis per pixel instead of
  three. Texture reads per pixel: ground 7 -> 5, concrete 4 -> 3, roads 3 -> 3 (same draw calls).
- New `ground_detail.png` (1024 px, R pebbles, G grass, B cracked concrete; `ground_detail.gd` in
  `tools/assets/textures/`). `LookPalette.ground_detail` picks the mix for the arena's ground.
- Look: `docs/screenshots/t064/`. Not checked: a real phone (FPS, texture shimmer while driving).

## T-063 Solo tournament (2026-12-26)

- Title -> TOURNAMENT: a ladder of five fights with stars, a boss with more HP in golden paint, a
  record (stars, then time) and a run that is saved between sessions. Rules: game-design §1.2.
- `TournamentProgress` (core, inside `profile.json`), `TournamentFlow` (ladder + navigation, kept out
  of `SceneRouter`), `TournamentScreen`; `ResultsScreen.show_tournament(stars)`.
- `BattleScene.foe_hp_scale` / `quit_handler`, `DamageHull.hp_scale`, `MatchController.fought_s`.
- Difficulty checked bot against bot with all five cars: a Normal bot in the player's seat won 5, 4, 3
  and 1 of 5 matches in fights 1-4, and 2 of 6 against the boss at HP x1.2 (small samples).
  Not checked: how hard it is for a person on a phone.
- Tests: `test_tournament_progress.gd`, `test_tournament_flow.gd`; capture `tournament_capture.tscn`.

## Release from a phone browser (2026-12-26)

- `release.yml` can be started by hand (Actions → Release → Run workflow, version typed in); it
  releases the newest `main` and creates the tag with the release. Pushing a `v*` tag still works.
- Not checked: a real run; GitHub shows the button only once this is on `main`.

## T-062 Paradise Island look fixes (2026-12-26)

- Water takes no shadows of its own (`shadows_disabled`): the shadow lies on the sea bed, softened by
  `sun_leak` in `island_ground.gdshader`. Before, it was drawn twice and turned bright blue.
- Horizon: the `Ocean` mesh runs 200 km out and its shader holds it inside the camera's far plane, so
  no grey band of sky-ground shows from above.
- Open sea: bent texture coordinates and wind patches (one more texture tap) hide the repeating tile.
- Waterfall: layered, lighter cliff; the sheet lands in the pool, white with sun behind it, foam spreads.
- Draw calls unchanged (duel start 135 before and after, Godot's count). Not checked: a real phone.

## T-061 Fewer draw calls, same picture (2026-12-25)

- Godot 4.8's mobile renderer issues one draw per mesh surface and never batches equal nodes; its
  own "draw calls" number (also in `DBG`) counts nodes, not draws. Numbers below are
  `vkCmdDraw*` calls counted in a wrapper around the Vulkan driver, whole frame with HUD.
- Boost Pad: bolts, chevrons and tracks are `MultiMesh`es (`BoostPadVisual`), 27 -> 9 draws per pad.
- Barrels: `BarrelBatch` draws all intact ones at once; a hit barrel uses its own meshes for the flash.
- Cars and crates: `ShadowMerge` joins a mesh's opaque surfaces for the shadow pass (same vertices,
  LOD steps, damage shapes).
- Duel start view: Desert 595 -> 470, Rooftop 490 -> 379, Scrapyard 554 -> 418. Barrels are no longer culled one by
  one: up to ~11k extra triangles per frame.
- Look: before / after captures (`docs/screenshots/t061/`) differ by rounding only.
  Not checked: frame rate on a real phone. Test: `test_draw_batches.gd`.

## T-060 Paradise Island arena (2026-12-25)

- `arena:paradise_island`: hill with two waterfalls (Golden Crate on top), palm groves, two stone
  arches, a shipwreck in two halves, a shallow lagoon closed by a reef. Nothing man-made but wreckage.
- New `ground.heightmap` in `layout.json` (`HeightmapGround`): one EXR gives collision, terrain mesh
  and the water depth in `ocean.gdshader`. `Ocean` extends `WaterZone`: same `driving.water_*` rules.
- `_shape.py` is the one height function: change it, then run `make_layout.py` and
  `build-assets.sh island_terrain`.
- Tests: `test_paradise_island.gd`, `test_loopback_paradise_island.gd`, all-arenas and bot audit.
  Not checked: frame rate on a real phone (the sea covers much of the screen).

## Whole-game review fixes (2026-12-25)

- Rooftop: a car that fell off came back on the nearest spawn even when another car stood there; the
  two were put inside each other and one hung on the other's roof for up to 13 s. `SpawnPicker` gives
  the nearest free spawn (also for a Compactor victim). Test: `test_free_spawn.gd`.
- Missions: wrecking the car in the paint-shop mission reset the drawn price to 8 zł.
- Interceptor: firing the plasma with the nose against a wall logged an engine error for each beam.
- Arena Select: the slanted `NEXT` arrow covered part of the right-hand cards.
- Checked: bots and random drivers on all arenas, all 9 missions (`test_mission_playthrough.gd`),
  menus in PL + EN at 20:9 and 4:3, duel / co-op / rematch / leave / lost peer over local ENet.
  Not checked: real phones (frame rate, touch, tilt, sound, vibration, Nearby, camera).

## Frost Pass review fixes (2026-12-25)

- The train threw cars off the bridges while it passed below: anything over the track counted as
  "on the roof". `Train` now looks for a bridge deck between the car and the roof first.
  Test: `test_cars_on_the_bridges_are_left_alone`.
- One pine (and its mirror) stood 3.5 m from the start camera when two cars start side by side
  (T-059) and hid part of the screen: `make_layout.py` keeps 6.5 m around the start cameras free;
  every other tree stays where it was.

## T-059 Two players together against bots (2026-12-25)

- The Host picks `DUEL` / `TOGETHER VS BOTS` + difficulty on Arena Select (`TwoPlayerModeRow`,
  `LobbyMode`). `match_start.bots` carries two roster cars; its presence makes the match co-op.
- `Teams` holds every team rule; more than 2 cars = co-op. `host_wins` / `guest_wins` are now per team.
  Code that needs "the other car" asks `Teams.aim_target` / `nearest_enemy`, never `1 - slot`.
- Wire: `car_count` in the snapshot, `protocol_version` 2 — **both phones need the new version**, an
  older one gets the "update the app" message. Co-op snapshots are at most 526 B.
- `HostCars` (split from `HostSession`) keeps the per-car state; `CoopHud` draws the partner / bot bars.
- Fixed on the way, in every 2P match: the Guest's gun fired twice as fast as tuned and boost lasted
  half as long for the Guest (`BattleScene` and `HostSession` both stepped the players), and
  guns could fire during the countdown. `test_net_battle.gd` guards the rates.
- A wreck can no longer be healed by a repair crate before the round ends.
- Checked: two desktop instances over local ENet played co-op with the same HP and positions on both
  sides. Not checked: real phones (frame rate with 4 cars, feel of two bots).
- At 295+ lines: `battle_hud.gd`, `bot_brain.gd`, `match_session.gd`, `wireless_lobby.gd`. Split before adding.

## T-027c Vehicle packs in 2P (2026-12-25)

- The 2P Garage offers downloaded cars (and the Vehicle Library). `lobby_state` carries the sender's
  `pack_spec`, `match_start` a `pack_hash`; roster-only matches send the same messages as before.
- The peer plays the pack as a transient `pack.<id>@peer` (spec physics, base car's visual at the
  pack's length) until the same zip is installed; the download runs in the lobby, is cancelled at
  match start (loading a model would stall the link) and resumes when the match ends.
- Never replaced by a download: a pack this phone drives itself, or a newer installed version.
- Installed packs now keep their zip checksum (`source.sha256`); older installs compare by version + physics.
- Loopback at 80 ms RTT: pack vs stand-in, 5 s of driving, max prediction error 0.004 m. Two desktop
  instances over LAN with an HTTP catalog: download and offline stand-in both played.
- `match_session.gd` is at 296 and `wireless_lobby.gd` at 300 lines: split before adding anything.

## T-058 Frost Pass: the train (2026-12-24)

- `Train` on `TrainSchedule` (pure function of the clock, `train.*` in the new `sim` category): 87 m,
  every 35 s, 22 m/s, warned 4 s ahead. The body is one convex hull with a pointed plough; under the
  bridges, where both sides are walled, the plough carries a car out before throwing it.
- The 2P world clock now slows down with slow-mo (Host `HostSession.world_ticks`, Guest `WorldClock`,
  no wire change): before, timed props ran at full speed while the cars were slowed. Also used by `CarLift`.
- Every peer throws the cars it simulates; damage is Host-only. Loopback at 80 ms RTT: trains at most
  0.13 s apart, one hit, cars at rest in the same place.
- Bots do not stop at the track: they skirt it on their side until the train is gone (`BotRail`).
  5 seeds, 70 bot-passes: 2 hits, 76 crossings.
- Mac render cost at one viewpoint: 66 draws / 125k primitives without the train, up to 97 / 170k with it.
- Crossing signals now face the drivers (they faced the track). Sounds: `tools/assets/train_sfx/`.

## T-057 Frost Pass: winter mountain arena (2026-12-24)

- Owner request. Fifth battle arena `arena:frost_pass`, built in (packs hold no scripts and are
  hidden in 2P). Railway on Z = 0 between two tunnels; the train itself is T-058.
- `IceZone` + `driving.ice_grip_mult` / `ice_traction_mult` (`sim`): applied in `DriveModel`
  (`ice_zones`), derived per peer. Loopback at 80 ms RTT: average prediction error 0.04 m.
- `layout.json` is generated: edit `tools/assets/alpine_kit/make_layout.py`, never the JSON.
- New kits `alpine_kit`, `skyline_frost`; road style and material `snow`; `LookPalette.dust_tint`
  (default = the old sand colour). Bridge clearance for the train: 4.3 m.
- `chassis_physics.gd` is at 297 lines: split it before adding anything.

## Vehicle Library server QR sharing (2026-12-23)

- Owner request: typing a long Vehicle/Arena Library API key on a phone is tedious; share all server
  settings (`carwars://library?u=...&k=...`) via QR code between phones.
- Pure GDScript QR encoder (`QrReedSolomon` + `QrEncoder`, ISO/IEC 18004 Versions 1–14, ECC M) and
  payload codec (`LibraryServerShare`: encodes `carwars://library?...`, also decodes plain http(s)
  URLs and JSON).
- Native QR scanners on both mobile platforms via `AndroidBridge`: Android Camera2 + ZXing
  `core:3.5.3` (`QrDecoder`, `QrScannerController`, `QrScannerOverlay`) and iOS AVFoundation
  (`ios-plugin/QrScannerBridge.swift` + `IosQrScanner`, wired into `export-ios.sh`).
- `LibraryServerDialog` adds `SHARE QR` (opens `LibraryQrDialog` with QR + `COPY LINK`) and
  `SCAN QR` (saves & reloads catalog automatically), with EN/PL strings.

## iPhone 2P over Wi-Fi (2026-12-23)

- Unicast probe discovery ([ADR 0026](decisions/0026-ios-lan-discovery-by-unicast-probe.md)), no Apple
  entitlement or plugin needed.
- Checked on the owner's iPhone against a Mac on the same Wi-Fi: iPhone as Host was found and joined
  over ENet; iPhone as Guest found the Mac Host and played (about 30 s logged).
- Owner confirmed iPhone + Android 2P. Both need this build: release 1.11.0 cannot find an iPhone.

## iPhone solo build, stage 1 (2026-12-23)

- Owner request. "iOS" export preset + `./scripts/export-ios.sh [--release] [--install]`, iOS icon,
  render scale 0.8, iPhone orientation mapping. Decisions and limits: [ADR 0025](decisions/0025-ios-solo-build.md).
- Owner: "steering jams, e.g. left on the pad". iOS repeats `pressed` (`long_press`) after 0.5 s; with
  the thumb outside the ring the touch lost its stick and never released. Repeats are now ignored,
  and leaving the app releases every held touch.
- Owner: "tilt does not work". Sensors come in the portrait frame on iOS (ADR 0025 item 3); new
  `platform/ios_rotation.gd` supplies the side, so steering, the round lock and the drive side work.
- Owner: "tilt works but I had to re-center". The countdown now keeps centring until GO (was one
  sample 1 s earlier). The Sandbox auto-centre (settled landscape grip) moved to `GyroProcessor`
  and now also covers switching tilt on in Pause, missions and the 2P Guest. Android too.
- Installed and started on the owner's iPhone 17 Pro Max (no crash in the first 25 s);
  owner confirmed stick, tilt and auto-centring on the phone. Other play checks: STATUS.md.

## Engine upgrade to Godot 4.8 (2026-12-22, branch `chore/godot-4.8`)

- Owner request. Versions, code changes and open checks: [ADR 0024](decisions/0024-godot-4-8-upgrade.md).
- Full `verify.sh` green; APK booted on the emulator into a solo match.
- Seen but not caused by 4.8 (also on 4.6.3): one full `capture-screenshots.sh` run can exceed its
  180 s limit; single `--shot` runs pass.

## T-056a Arena pack format, runtime loader & dynamic `ArenaRegistry` (2026-12-13)

- Owner: downloadable arenas from the server just like vehicle packs (ADR 0023 — data only, zero `.gd`).
- Added `game/arenas/pack/`: `ArenaPackManifest` (`format: 1`, `pack.<id>`, `palette`, `missions_only`),
  `ArenaPackArchive` (whitelisted `.zip`: `manifest.json`, `layout.json`, optional `missions.json`, `thumb.png`,
  `assets/*.glb`; rejects scripts/pck/traversal), `ArenaPackInstaller` (SHA-256, staging, atomic replace,
  uninstall), `ArenaPackLoader` (`user://arena_packs/` scan + `.glb` triangle cap validation), and generic
  `PackArena` (`pack_arena.tscn` + `.gd`).
- Dynamic `ArenaRegistry`: `register_pack`, `unregister_pack`, `pack_ids`, `is_pack`, `pack_manifest`,
  `pack_dir`, `instantiate(id)`, `ids(include_packs := true)` (2P `ArenaSelectScreen` hides packs via
  `ids(false)`). `BattleScene`, `SandboxWorld`, and `MissionScene` now instantiate via `ArenaRegistry.instantiate`.
- `LayoutSchema.validate` + `ArenaBuilder.build` + `SceneryBatcher` now support `pack://assets/<name>.glb`
  loaded via `GLTFDocument` and automatically GPU-batched into `MultiMeshInstance3D`. `SceneRouter` scans
  installed arena packs at boot alongside vehicle packs.
- Tests: `game/tests/sim/test_arena_pack.gd` (manifest, archive script rejection, SHA-256 ZIP install/uninstall,
  runtime `.glb` batching, 90-frame drive on a pack arena). Next: `T-056b` (Online Arena Library + server).

## T-055 Education Town: a big arena built for missions (2026-12-13)

- Built `arena:education_town` (`game/arenas/education_town/` + generator `tools/assets/education_town/make_layout.py`):
  300 x 300 m daytime learning town (`missions_only: true` in `ArenaRegistry` and `LayoutSchema` so it stays
  out of battle Arena Select, `ArenaRegistry.ids()` returns battle arenas, `all_ids()` returns all; `LayoutSchema`
  allows up to 340 m and optional combat-only pad counts for `missions_only`; `ArenaDecor.place_scenery` scales
  playable collider bounds to the arena's `size_m`).
- Implemented all 6 owner-picked zones (`EducationTownZones`) with big readable `Label3D` numbers/signs:
  - **Zone 3 (Number Islands):** NW blue lake, 4 grass islands (`4`, `6`, `8`, `10`), 4 jump ramps + 2 boost pads.
  - **Zone 4 (Numbered Rooftops):** NE plaza with 4 distinct-height towers (`10`, `16`, `22`, `32.3 m` — `4`, `8`, `12`, `16`),
    `car_lift` flush with Tower 4's roof, and 2 `drone` pads (roof + plaza).
  - **Zone 6 (Number Skittles):** SW bowling lane with `KRĘGLE · SKITTLES` arch, 6 giant physics bowling pins (`1`–`6`), boost run-up.
  - **Zone 8 (Answer Drawbridge):** North Boulevard canal + 3-lane `BRAMA · MATH GATE` (`3`, `5`, `7`) + center `garage_door`.
  - **Zone 10 (Coin Street):** SE boulevard with `ULICA MONET · COIN STREET` arch and 9 giant golden `1 zł` / `2 zł` / `5 zł` coins.
  - **Zone 11 (Paint Workshop):** South Square drive-in `LAKIERNIA · PAINT SHOP` with working `garage_door`, price board (`5 zł · 8 zł · 12 zł`) + colour swatches.
- Mobile GPU budget: scenery batched via `SceneryBatcher`, distant blocks/trees shadowless, shared zone materials;
  full 300 m overview renders in **199 draw calls / 47.8k primitives** (`ET_RENDER_STATS`).
- Look comparison vs `docs/screenshots/look-target/wide.png`: shares `world_environment_base.tres`, `warsaw_palette.tres`,
  `world_surface` / `road_surface` / `water_surface` shaders; brighter daytime palette with large high-contrast educational
  signage across the wider 300 m footprint. Captures in `docs/screenshots/t055/{wide,islands,rooftops,skittles,drawbridge,coins,workshop}.png`.
- Tests: `game/tests/sim/test_education_town.gd` (`missions_only` exclusion, 300 m contract validation, all 6 zones, 3 s drive).
  Waiting for owner: phone FPS check.

## T-054 Mission Mode engine: read the task, drive it, learn (2026-12-13)

- Owner: separate single-player **Mission Mode** (Title → `MISJE` / `MISSIONS`) for 2nd-grade
  reading + math inside driving goals, with no combat, no weapon crates, and no time pressure.
- Engine under `game/missions/` + `game/core/math_quiz.gd`: `MathQuiz` (levels 1–4, 3 choices),
  `MissionGoal` (`knock_count`, `pick_zone` gate/spots, `reach_zone`, `pickup`), `MissionCatalog`
  (`missions/warsaw_bemowo/missions.json` with 6 missions), `MissionDirector` (intro → running →
  result → retry/next → summary; `SETTLE_TICKS = 3` after reset teleport; adaptive level + stars
  saved in `ProfileStore`), `MissionMarkers` (3D gate/board/lane numbers, spot rings, reach beacon),
  `MissionHud` (task card, top bar, counter, DONE button, result/summary cards, `DriveControls`,
  `EdgeArrow`), `MissionScene` (`ui:missions`, `SceneRouter.goto_missions`, `PauseMenu` → Title).
- 5 `match.mission_*` tuning keys + schema, 14 `TITLE_MISSIONS`/`MISSION_*` EN+PL strings.
- Tests: `test_math_quiz.gd`, `test_mission_goal.gd`, `test_mission_catalog.gd`,
  `test_mission_director.gd`, `test_mission_markers.gd`, `test_mission_hud.gd`,
  `tests/sim/test_mission_scene.gd`; capture `tests/capture/mission_capture.tscn`.
- Emulator check (`Medium_Phone_API_37.0`, `build/car-wars-debug.apk`): Title `MISSIONS` → Warsaw
  intro card → `GO!` → running HUD + `24m` edge arrow → `PAUSE → BACK TO MENU` back to Title;
  `0` `SCRIPT ERROR`s in logcat; screenshots in `docs/screenshots/t054/`. Next: `T-055` Education Town.

## T-053 Drone Crate: the car turns into a low-flying hover drone (2026-12-12)

- Owner: "Skrzynka, która przemienia zachowanie samochodu w poduszkowiec albo nisko latający dron
  ... gdy zlatuje z dużych budynków powinien powoli opadać ... na dachu budynku, do którego prowadzi
  winda". New pad kind `drone` (`DroneCrate`, `drone_crate.glb`: sky-blue crate, white quadcopter
  emblem + `DRONE`, hi-vis corners). Warsaw: one on the tower roof (ride the car lift up); sandbox
  test field: one at (24, 0, -24).
- `ChassisPhysics.hovering` -> `HoverModel` replaces suspension + drive: holds the body centre
  `driving.hover_height_m` (1.7 m) over the highest ground under it, sinks at most
  `hover_fall_mps` (3.2 m/s) with no ground in `hover_reach_m` (roof jumps glide down), hovercraft
  drive (coasts, low side grip, turns on the spot, leans into turns). `match.drone_duration_s` 20 s,
  then it lands only once ground is in reach; respawn 30 s; round reset clears. 2P: snapshot
  `Flag.DRONE` (bit 11) written/read by `PickupManager`, so both cars on the Guest follow it.
- Look (owner's DeLorean photos): `DroneRig` folds each wheel flat under the sill on a strut
  (rim down, tyre top swinging out), with a spinning rotor + cyan thrust disc under it (`vfx.drone_*`).
- `chassis_physics.gd` was at the 300-line cap: impact detection moved to `impact_probe.gd`.
- Tests `test_drone_crate.gd` (6), `test_loopback_drone.gd`; capture `tests/capture/drone_capture.tscn`
  (`CW_DRONE_VIEW=low|side`), crates capture shows the new crate. Not done: rotor sound, HUD timer,
  bots don't seek the pad. Waiting for owner: feel check on the phone (Warsaw roof -> jump off).

## Warsaw: lamp hits you can feel, no "P" signs (2026-12-12)

- Owner: "Jak się rozwala lampę to na samochodzie powinno być czuć jednak jakieś uderzenie".
  `KnockableLamp.hit_car`: the car that knocks a lamp loses `weapons.lamp_hit_speed_loss` (22 %)
  of its speed, at most `lamp_hit_max_loss_mps` (4 m/s), and gets a yaw jolt from a backward push
  at the pole (`lamp_hit_yaw`; right front corner -> nose swings right). Every peer whose own car
  is within 4 m of a lamp that starts to fall shakes its camera (`vfx.lamp_hit_trauma` 0.35) and
  plays `landing_thud`. Test `test_knocking_a_lamp_slows_the_car_and_swings_it_toward_the_pole`.
- Owner: "Mieliśmy też usunąć znaki Parking": the two blue "P" signs by the car-park ramps are gone
  from `parking_podium` (warsaw_kit `_buildings.py`, regenerated; 272 triangles, one material less).

## T-052 Vehicle library: each game sees only the cars it can load (2026-12-12)

- Owner: "Tak, dodaj minimalną wersję gry" (1.8.0 phones must not get Ibiza v13). The app does not
  know its version name at runtime and 1.8.0 sends nothing new, so the filter uses pack caps: the
  game sends `X-CarWars-Pack-Caps` (`LibraryCatalog.caps_header`), the server's `/catalog.json`
  keeps only packs within them (`build_catalog.filter_catalog`; no header = the 1.8.0 caps, 60k
  triangles / 8 MB). Catalog entries carry `triangles`, `materials`, `glb_bytes`, `texture_px`;
  over-cap entries are `unsupported` in the game (static hosts). `GAME_CAPS` (1.8.0, 1.8.1) gives
  each pack its first game version, shown in the panel ("Dostępne od gry", badge "gra 1.8.1+").
- Tests: `test_catalog_caps.py` (3), `test_vehicle_library` over-cap entries + caps header.
  Checked in a throwaway server: no header -> Ibiza v13 hidden, 1.8.1 caps -> listed.

## T-051 Vehicle library: admin panel in the browser (2026-12-12)

- Owner: "Potrzebuję jakiegoś sposobu zarządzania tym katalogiem pojazdów", chose a browser panel:
  list with pictures, "po kliknięciu szczegóły i widok jak w garażu z obrotem". The pack server
  (`tools/vehicle_packs/server/`) serves `/admin` (`admin.py` routes, `admin_store.py` folder
  operations, `admin.html` page) with its own `CARWARS_ADMIN_KEY`. Owner: "Logowanie powinno być
  rozwiązane podobnie jak w compose-cast - być częścią ekranu a nie w dialogu": a login form on the
  page (`admin_login.html`), then a session cookie (`admin_auth.py`: HttpOnly, SameSite=Strict, path
  `/admin`, 7 days, in memory), Wyloguj, 5 wrong passwords lock an address out for 15 minutes.
- Lists cars in the catalog (`packs-src/`) and waiting (`staging/`) with picture, version, triangles,
  size, `check_pack` problems and whether the served catalog has that version; the detail is a
  turntable 3D view (`model-viewer` 4.0.0 from ajax.googleapis.com) plus manifest and physics.
  Actions: publish (refused with problems or a version not above the live one), unpublish, delete
  (to `data/trash/`, never erased), "use this view as the picture" (writes the pack's `thumb.png`;
  the server's own render of the 185k-triangle Ibiza had grey blotches), upload a `model.glb`
  (new id: base car physics; existing id: manifest kept, version + 1). Changes are POSTs with an
  `X-CarWars-Admin` header (no cross-site posts); the catalog rebuilds after each one.
- `test_admin_store.py` (5 unittest cases), `test_admin_auth.py` (3); checked end to end in a throwaway container on a copy
  of the owner's data with headless Chrome captures of the list and the 3D detail.

## T-050 Vehicle packs: 200k-triangle / 14 MB caps, smoother Ibiza ST (2026-12-12)

- Owner: "z tyłu samochodu seat ibiza na dachu światło załamuje się nierówno widać trójkąty",
  then "Zwiększmy limit trójkątów najpierw i poprawmy" / "Myślałem bardziej o 200 tys".
  `packs.max_triangles` 150 000 -> 200 000, `packs.max_glb_mb` 10 -> 14, `packs.max_download_mb`
  16 -> 18 (the server's `build_catalog.py` reads the same values: rebuild its image on deploy).
- Converter v13 (`~/car-wars-server/tools/convert_seat_ibiza_st.py`): paint panels keep 50 % of
  their triangles (was 21 %), the roof and its rear lip 60 %: no faceted highlights on the roof
  and doors. 185k triangles, 11.3 MB, 20 materials. Transferring normals from the full-density
  mesh made jagged dark bands on the coarse roof (rejected). v13 waits in `data/staging/` until a
  release with these caps.
- Phone (Warsaw, Ibiza as the player car, v13 / v9 alternated twice, 4 samples each): v13 prims
  363k vs 237k, FPS 51 vs 48, GPU 14.4 vs 15.8 ms (noise), VRAM 229 vs 224 MB: no measurable cost.

## T-049 Scrapyard Ring: oil slicks (2026-12-11)

- Owner: "Na arenie złomowisko powinny być plamy oleju, jak się wjedzie w taką plamę to samochód
  wpada w krótkotrwały poślizg". Six point-symmetric glossy black slicks (prefab `oil_slick`,
  `OilSlick`) on the ring roads and the pit floor. Entering one: `driving.oil_slip_s` (1.1 s) of
  12% lateral grip and 15% steering authority (`DriveModel.slip_left_s`) plus a yaw kick that
  grows with speed (`driving.oil_spin`): ~36 deg at 16 m/s, then grip returns. Static geometry,
  derived per peer like shallow water (nothing replicated).

## T-048 Desert Canyon: destructible gas stations inside the walls (2026-12-11)

- Owner: "Ta stacja benzynowa powinna być wewnątrz ogrodzenia, powinna mieć więcej detali i
  powinna dać się wysadzić, uszkodzenia podobnie jak samochód 5 stopni i na końcu wielki wybuch".
- Both stations moved from outside the walls (x = +-97) into the NW/SE corners (+-53, +-72) and
  became prop kind `gas_station` (`DestructibleStation`, ids 22-23): solid office, canopy posts,
  deck and sign post. New model pieces (`arena_kit/_station.py`): station with window frames,
  vending machine, ice chest, bins, air post, AC unit, ladder, wall lamps, bollards, kerbs, oil
  stains, propane cage, crates and tyres; `_glass`, `_canopy`, `_sign` (price board) and `_ruin`.
- Damage from weapons, rams (`station_ram_min_mps` 6, 2.5 hp per m/s over) and barrels / pumps
  going off nearby walks the car's stages: glass out + lights dead, soot + grey smoke, char +
  fire + black smoke + sagging canopy, then at 0 HP (`station_hp` 300) four staggered bursts,
  70 dmg / 15 m/s push within 20 m, its pumps chain, KO boom, burning ruin (flames die after 14 s).
- Real `gas_pump` props now stand on the canopy islands (two per station, ids 18-21).
- Owner follow-up ("Ten walec nie powinien stać zaraz obok stacji … dach … po zniszczeniu unosi się
  w powietrzu"): the rock pillars beside the stations moved to (+-72, +-42); the ruin no longer
  has a canopy propped up in mid-air: the charred deck (`gas_station_canopy_fallen`) drops from
  its height onto the buckled posts (0.75 s free fall, small bounce) and lies flat.
- Network: hits batched into `prop_hit` (8 hp or a stage change) so a Guest sums the same stage;
  `prop_destroyed` + `intact_props_mask` remain the truth for the ruin.

## T-047 Warsaw: street lamps a car can knock down (2026-12-11)

- Owner: "Lampy powinny być możliwe do zniszczenia przez samochód". The 18 lamp posts were
  scenery without a collider. Now prop kind `lamp_post` (`KnockableLamp`, ids 16-33): solid for
  slow cars, knocked over just before contact at `weapons.lamp_break_speed_mps` (6 m/s) or by
  weapon damage (`weapons.lamp_hp` 25); the post topples about its base the way the car went
  (0.9 s, small bounce), lies there until the round resets. Synced like the guardrails
  (`prop_destroyed` whose `pos` is 1 m toward the fall, `intact_props_mask`); break sound = guardrail clank, lower pitch.

## T-046 Warsaw: realistic city panorama + flicker fixes (2026-12-11)

- Owner: "Panorama miasta wygląda jakoś za mało realistycznie" (photo of the Warsaw centre).
  The flat painted silhouettes are replaced by a Cycles render of an original stylised 3D city
  (`tools/assets/skyline_warsaw/`): stepped palace tower with pinnacles and a gilded spire, a
  glass tower with a mast, a twisted white-ribbon tower, glass and concrete offices, panel blocks,
  a tree belt; lit by the arena's sun, glass reflects the sky, distance haze. 8192 x 512
  (22.8 px/deg, was 11.4), 5.6 MB in VRAM (was 2.8). Other arenas' panoramas unchanged.
- Owner: "Na budynku z garażem podziemny widać ruszające się czarne, małe kwadraty": the modern
  tower's fins were coplanar with the floor-slab edges (z-fighting + baked AO); fins now stand 6 cm proud.
- Owner: "kółko pod tą skrzynką apteczną miga": pickup base discs (0.04 m) sat exactly on road
  strips (0.04 m + 3 mm steps). Strips now 0.008-0.038 m, disc 0.055 m; unit test keeps the gaps.
- `warsaw_preview`: `CW_WARSAW_CAM` ad-hoc camera.
- Owner: "Ta mała satelita się dziwnie kręci … nie wygląda realistycznie": the rooftop radar dish
  spun about the model origin (~2.5 m off the dish, so it orbited); now it sweeps +-43 deg about
  its own centre, eased with a dwell at each end, 16 s per cycle.

## T-045 Warsaw: grassy sledding hill by the basketball court (2026-12-11)

- Owner: "W arenie warszawa obok boiska dodaj górkę taką obrośniętą trawą jak do zjeżdżania na
  sankach średniej wielkości", then "Trochę za bardzo obrośnięta roślinami ta górka".
- New terrain type `hill` (`LayoutSchema`, `ArenaBuilder._hill` / `hill_height`): elliptical base,
  cosine fall-off from an off-centre `crest`, foot sunk 0.15 m below the ground; trimesh collision
  = the visual mesh (24 rings x 64 segments, ~3k triangles).
- New surface material `grass` (`surface_grass.tres`: ground slot, lusher `tint`, few dirt
  patches). `world_surface.gdshader` gained `tint`, weighted by vertex `COLOR.a`, so the hill fades
  into the park ground at its foot (RGB stays the baked-AO channel).
- `make_layout.py`: hill 24 x 22 m, 4 m high, west of the park's main path across from the court
  (crest 2.5 m west of centre: long gentle run toward the court, steeper back); two trees moved
  off it; 7 grass tufts round its lower slopes only. `warsaw_preview` views `hill`, `plan`.
- Test `test_warsaw_sledding_hill_collides_and_is_drivable` (crest ray height, car drives up the
  east run and over the top without flipping); every Warsaw waypoint edge still drivable.

## T-044 Ibiza ST pack v10: T-043 detail on the real-car pack (2026-12-11)

- Owner: "Powinniśmy też wprowadzić te zmiany w Ibiza ST", then photos of the real car: "Takie
  światła chciałbym z przodu i tak samo przód ma za mało detali". Game: `packs.max_triangles`
  60 000 -> 150 000. Converter v10 (`~/car-wars-server/tools/convert_seat_ibiza_st.py` +
  `ibiza_underbody.py`, uses this repo's `_mesh_kit.py` / `_ao_bake.py`): 143k triangles,
  8.8 MB, 20 materials. Interior, wipers and brake calipers kept; lighter decimation (body 21 %
  instead of 10 %); front keeps its honeycomb grilles, fog-lamp bezels and headlight insides;
  headlights are a chrome reflector with the projector lens and a glowing LED strip along the lower
  edge (was: the whole lamp glowing); front plate; tinted see-through glass; FWD underside
  (subframe, oil pan, gearbox, drive shafts, exhaust with catalyst + silencer, tank, torsion beam,
  sills, ribs, spare-wheel well); baked AO; paint red of the owner's photos.
- Phone (Warsaw, Ibiza as the player car): v10 prims 308k vs v9 234k, GPU ~13.9 vs ~14.7 ms,
  52-58 FPS both. Garage shows it (pack copied in with `run-as`).
- `tests/capture/car_closeup.tscn`: `CW_GLB` (a pack model) / `CW_PACK_DIR` (through `PackLoader`),
  views `nose`, `nose34`. v10 is staged in `~/car-wars-server/data/staging/`: v1.8.0 clients
  (60k / 8 MB caps) would reject it, so it goes to `packs-src` after the release with T-042/T-044.
- Follow-up (owner photos of the real lamp, "pasek led w kształcie litery L"): converter v11 —
  segmented LED daytime light shaped like an L (14 segments on a black channel: lower edge, then up
  the tall outer edge, just behind the cover glass); turn signal moved to the lamp's inner pointed
  part. Staged as manifest version 11. `car_closeup` view `lamp`.

## T-043 Roster cars: more detail, realistic underside (done 2026-12-11)

- Owner: "Tak, zrób to na wszystkich. Dodatkowo spód samochodu powinien wyglądać bardziej
  realistycznie." All five roster cars (`tools/assets/roster/`), 16-25k triangles (budget 50k):
  - `_underbody.py`: ladder frame, cross-members, floor ribs, oil pan, gearbox, drive shaft,
    differential (front-engine cars) or skid plate + transaxle (viper), exhaust run with mufflers
    into the tailpipes, strapped fuel tank; the tub floor is the new `underbody` material.
  - `_interior.py`: seats, headrests, dash, steering wheel, wipers; greenhouse gets a dark inner
    shell (solidify) and see-through tinted glass (alpha 0.62, BLEND); muscle cars get chrome
    window surrounds and raised white-letter tyres (`stripe` colour: gold on the Interceptor).
  - Tub subdivided twice (rounder panels), rounder greenhouse bevel, 48-segment tyres, finer rims.
  - Baked AO in vertex colours (`bake_ao_vertex_colors(..., linear=True)`: byte colours are sRGB,
    so they are stored pre-encoded or the export would darken the multiplier); Godot's glTF
    import multiplies the albedo by them, the P1/P2 paint tint keeps working.
  - Paint clear coat in game (`PrototypeVisual.PAINT_CLEARCOAT`).
- Phone A/B (Warsaw, Auto 0.6): GPU ~14.7 vs ~14.5 ms, 53-60 vs 52-58 FPS, VRAM +3 MB.
- Test `test_roster_models.gd`; look `tests/capture/car_closeup.tscn` (front/rear/side/top/under);
  new garage thumbnails and README screenshots.

## T-042 Auto render scale 0.6, pack model limit 10 MB (done 2026-12-11)

- Owner on the T-041 study: "60% jest ok". `rendering/scaling_3d/scale.android` 0.75 -> 0.6 (Auto),
  Low 0.6 -> 0.5 (plus no shadows / glow), High stays 0.9 (`ProfileStore.QUALITY_SCALE_3D`).
  Warsaw on the owner's phone: ~40 -> 54-59 FPS. `packs.max_glb_mb` 8 -> 10.

## T-041 Car detail budget + render-scale study (done 2026-12-11)

- Owner: "Dlaczego ograniczyliśmy skomplikowanie modeli samochodów?" Phone A/B in Warsaw (Auto):
  every roster car 4x denser (45-64k tris) cost nothing with Godot's import LODs (prims 179k ->
  204k) and ~+0.3 ms GPU with LODs off (282k), FPS ~40 either way. Roster budget 16 000 -> 50 000
  triangles + 20 materials (`tools/assets/roster/generate.py`, ADR 0016 item 7); packs get
  `packs.max_materials` 20 (`PackLoader.material_count`; roster cars use 14-18, hosted packs 10-18).
- Render-scale study (Warsaw, Auto preset, 2 alternating passes x 4 samples, not shipped):
  scale 1.0 -> GPU ~21 ms / 39-40 FPS; 0.75 (current Auto) ~18.3 ms / 39-44; 0.6 ~14.5 ms /
  54-59; 0.5 ~12.5 ms / 57-60 (visible jaggies on shadow edges and poles); 0.6 + FSR 1 looks and
  costs the same as bilinear 0.6. About 9 ms of the frame does not scale with resolution (shadow
  map, vertex work), so 0.6 is the step that crosses the 16.7 ms line of the 120 Hz panel.

## T-039 Warsaw facades: lighter weathering (done 2026-12-11)

- Owner on v1.8.0: "elewacja tych budynków w Warszawie wyszła zbyt brudna". `_ao_bake.py` gains
  `grime_strength` (0 = clean, 1 = the T-038 streaks + street band); the Warsaw kit bakes with
  `grime_strength=0.3` and AO `strength=0.75` (was 1.0 / 0.9). Farm and arena-kit bakes unchanged.
- Regenerated `block_tall`, `block_modern`, `school`, `parking_podium` (imports stay VRAM + mipmaps)
  and the `arena_warsaw_bemowo.png` thumbnail. Look: `warsaw_preview` views `blocks` / `street`.

## T-038 Arena look: baked AO + painted horizon panoramas, v1.8.0 (done 2026-12-11)

- Owner: "Czy w Godot jesteśmy w stanie uzyskać lepszą grafikę?", then "Zrób takie usprawnienia
  dla wszystkich aren … zaktualizuj obrazki aren, README, screenshoty i wydaj". `LightmapGI` cannot
  be baked from a script and the arenas are assembled at runtime, so Blender bakes instead
  (`tools/assets/_ao_bake.py`): colour x AO (5 m, temporary ground plane) into one texture per
  building that keeps its materials — Warsaw blocks / tower / car park (2048 px, + world-space
  rain streaks and a street dirt band), school (1024), farm barn (2048) + silo, desert gas
  station, tank, billboard — and AO into vertex colours for the desert rock formations
  (`world_surface.gdshader` multiplies by `COLOR`; meshes without colours read white). Baked
  textures import VRAM-compressed with mipmaps (lossless 2048 px ones cost ~22 MB VRAM each).
- `look_sky.gdshader` replaces `ProceduralSkyMaterial` in `ArenaLook`: the same gradient + sun
  glow plus a painted panorama per arena (`LookPalette.skyline*`, `tools/assets/skyline/`: Warsaw
  city with a Palace-like tower, farm hills and farmsteads, desert mesas, scrapyard stacks and
  cranes, dusk city with lit windows), left out of the radiance pass. A first try with a 290 m
  geometry ring cost ~10 FPS on the owner's phone (alpha discard over most of the sky; the
  `CylinderMesh` side also covers only part of the V range); the sky pass costs nothing extra
  (A/B on the phone within noise).
- `DBG` shows draw calls (+ shadow pass), primitives, objects, measured GPU / CPU render time,
  physics time and VRAM. New arena thumbnails, README screenshots + arena gallery.
- Phone test pass found: Settings → Graphics quality was saved but never applied. Now Low =
  no sun shadows / glow + 60 % 3D scale, Auto = the Android default 75 %, High = 90 %
  (`ProfileStore.apply_quality`, at boot and on change). The GPU was the limit (11–20 ms, a 120 Hz
  panel drops to 40 FPS past 16.7 ms); Warsaw's shadow pass (141 draw calls) cost ~9 ms, so phones
  now use one shadow cascade over 55 m (`ArenaLook.MOBILE_SHADOW_DISTANCE_M`).
- Tests: `test_look_vfx.gd::test_sky_shader_paints_each_arena_panorama`. Look: `warsaw_preview`
  views `street|blocks|horizon` (new).

## T-037 Warsaw car lift in sync on both phones (done 2026-12-10, v1.7.1)

- Review of v1.7.0: each phone ran the lift from its own arena load time, so in 2P the platforms
  could be seconds apart. New shared world clock: `Authority.world_tick()` (Host: `sim_tick`;
  Guest: `GuestSession.host_tick_estimate`, newest snapshot tick + one RTT, eased in, snaps past
  30 ticks). `CarLift.clock_s()` uses it in 2P; Solo keeps the local cycle.
- Tests: `test_loopback_car_lift.gd` (Guest lift loaded 45 ticks late: platform diff 0.40 m = the
  intended one-RTT lead, prediction error 0.065 m; the old code fails with 3.4 m),
  `test_car_lift.gd::test_warsaw_car_rides_lift_and_drives_onto_roof` (rides up, drives 14.5 m on the roof).
- Removed the unused generated `warsaw_kit/parked_*` cars and `_parked_cars.py`.

## Fix: Warsaw car lift frame and roof house (2026-12-10, v1.7.1)

- Owner: the lift frame stuck out above the tower roof and a car drove through it; the rooftop box
  let cars through too. The guide rails now end at roof level (32.3 m) and the top beam (a mesh
  with no collider) is gone; the `block_modern` roof house (6 x 4 x 2.6 m) got a box collider in
  `make_layout.py`. Test: `test_car_lift.gd::test_warsaw_lift_frame_ends_at_roof_and_roof_house_is_solid`.
  Look: `warsaw_preview` view `roof`.

## T-036 Denser arena scenery, Warsaw car lift & parked cars, in-game Credits (done 2026-12-10)

- Scenery: Desert 62 → 163 items, Prairie 74 → 231, Scrapyard 51 → 123 (CC0 Quaternius trees,
  generated grass / wildflower tufts, desert scrub, rock clusters, reeds; `tools/assets/foliage`).
  `SceneryBatcher` (`arenas/scenery_batcher.gd`) draws repeated scenery as `MultiMeshInstance3D`
  groups per (scene, shadow, fade); ground details fade out past 95 m. Colliders unchanged.
- Warsaw: 19 parked cars (Sketchfab "Car" by Elbolillo, CC BY 4.0) along both outer streets, elms
  (Jagobo, CC BY 4.0) + Quaternius trees in the park, and `CarLift` (`sim/props/car_lift.gd`,
  prefab `arenas/prefabs/car_lift.tscn`): an `AnimatableBody3D` platform that carries a car to the
  tower roof on a deterministic cycle; suspension subtracts the platform's `surface_velocity`.
  Garage doors open closer and slower (`weapons.garage_door_range_m` 11, `open_per_s` 1.0);
  driving against a conveyor belt drags the car down to 72 % of its top speed.
- Owner approved CC BY 4.0 with credits: ADR 0003 amended (no NC / ND), `LICENSE-ASSETS.md`
  updated, Settings → Credits (`ui/credits_panel.gd`, EN/PL) lists authors, titles, links and
  licenses. `test_credits_panel.gd` fails if a CC BY row is not on the panel.
  Capture: `tests/capture/credits_capture.tscn`.
- Released as `v1.7.0` together with T-033..T-035.

## T-035 Warsaw conveyor belt (done 2026-12-10)

- Owner: "taśma na ziemi jak na lotniskach, ruchoma, przesuwa samochód, szerokości jednego pasa".
  `ConveyorBelt` (`sim/props/conveyor_belt.gd`) + prefab `arenas/prefabs/conveyor_belt.tscn`
  (20 x 3.6 m, rubber with yellow chevrons scrolling the way it moves, steel rails and comb plates).
- Moving ground, not a push: `ChassisPhysics.set_belt` / `ground_velocity()`, and `DriveModel.apply`
  measures every speed relative to it. A held car rides at the belt speed, throttle adds to it
  (Bruiser at 0.6 throttle: 15.2 m/s plain, 21.6 with the belt, 2.2 against it).
  `driving.conveyor_speed_mps` 8 (`sim`, TUNE → DRIVING). Derived per peer like `WaterZone`.
- Warsaw: 40 m on one lane of each side street (west runs north, east runs south, both toward the
  cross street). Also fixed: the car park trench rails had no colliders (a fast car beside the
  trench dropped in sideways and flipped) — now 1 m rail boxes along both edges.
- Tests: `test_conveyor_belt.gd` (rides, with / against, off the belt), `test_loopback_conveyor_belt.gd`
  (Guest rides 65 m in 4 s, max prediction error 0.30 m). Look: `warsaw_preview` view `belt`.

## T-034 Sandbox: pick any arena and any car (done 2026-12-10)

- Owner: "W sandbox chciałbym móc wybrać dowolną arenę i dowolny samochód tak żeby się pobawić".
  Title → SANDBOX now opens the Garage (roster cars and installed packs), then Arena Select with
  `for_sandbox` (title CHOOSE ARENA, a "Test field" card first, no difficulty row, PLAY ▸).
- `SandboxWorld` (`arenas/sandbox/sandbox_world.gd`): on an arena it removes the test field's
  Look / Ground / Props / Scenery and instances the arena scene; spawns, pads, props, hazards and
  the TUNE bot's waypoints come from the arena layout. The test field and the net spike unchanged.
- Thumbnail `arena_sandbox.png` (`capture_arena_thumbs.gd` strips the sandbox script).
- Tests: `test_sandbox_pick.gd` (router flow; test field keeps its ground; every arena holds both
  cars). Look: `tests/capture/sandbox_arena_capture.tscn` (`CW_SANDBOX_ARENA`, `CW_SANDBOX_PICK=1`).
- Also: the Warsaw play tower slide was rebuilt (its chute rose away from the deck).

## T-033 Warsaw Bemowo arena (done 2026-12-10)

- Owner request (aerial plan of a Bemowo estate + photos): daytime housing estate, 164 x 164 m.
  `tools/assets/warsaw_kit/` (Blender): `block_tall` (cream panels, stacked blue balconies),
  `block_modern` (white slab-and-fin grid, dark recesses, glass rails), `parking_podium`,
  court + hoops, swings, slide, lamps, benches; Kenney Car Kit cars parked by the side streets.
- Owner: "an underground car park, with a ramp going down under the ground" — the arena ground
  plane is y = 0, so the whole street level is raised to 4.4 m (20 terrain boxes over ±300 m with
  a hole); the car park floor is the real ground. Ramps (14°) go down in concrete trenches from
  the east and west with rails, "P" signs and hazard lintels; pillars, ceiling lamps and a warm
  glow inside (no sun reaches it, so it would turn sky-blue); a crate and parked cars inside; the
  tower stands on the plaza over it (crate on the plaza).
- Owner photos of a primary school: brick ground floor, two white floors, sign on the street side,
  blue roof court; a 36 m ramp (14°) along the park side + landing with rails to the roof (crate).
- `make_layout.py` writes `layout.json` (colliders from the same `_dims.py` as the meshes):
  4 blocks + school, park paths, court, playground, kicker jump after a boost, 6 crates, 13 pads,
  16 barrels, 34 waypoints (car park ramps, school ramp, jump). `warsaw_palette.tres` (day, light fog).
- Tests: `test_all_arenas.gd` covers 5 arenas; every Warsaw waypoint edge driven (down into the car
  park and out, up to the school roof, jump). Look: `tests/capture/warsaw_preview.tscn` (`wide|podium|garage|court|school`).
- T-032 follow-up: filler cells keep the 2 x 2 card size on a short last page.
- Owner follow-ups: roll-up garage doors at both car park gates that block the way when shut
  (owner: "a gate that does not block is no gate"): `sim/props/garage_door.gd` (`GarageDoor`,
  `AnimatableBody3D` on `world`, prefab `arenas/prefabs/garage_door.tscn`) rolls its shutter up
  while a car is within `weapons.garage_door_range_m` (22) at `weapons.garage_door_open_per_s`
  (1.6), both `sim`; openness is derived per peer from the cars like `WaterZone` (nothing
  replicated); the collider is the still-closed part of the shutter. Tests: `test_garage_door.gd`
  (opens / closes / a shut door stops a car), `test_loopback_garage_door.gd` (Host and Guest open
  it for the same ticks, prediction error 0.18 m). A test run had saved a door override into the
  developer's `tuning_overrides.json` (TUNE clamps to the schema min); removed, the test now uses
  `range_override_m` instead of the tuning;
  the Golden Crate sits in the car park (pad lifted to 0.08 m: its 0.04 m disc z-fought the
  painted floor), a crate at the park centre; school sign no longer mirrored, a glazed double-door
  entrance under it.

## T-032 Arena Select: pages switched with left / right arrows (done 2026-12-10)

- Owner request before the 5th arena (T-033 Warsaw): cards on pages of 4 (2 x 2 grid), ◀ / ▶
  beside the grid (hidden with one page, disabled at the ends), a horizontal swipe over the grid
  (90 px) also turns the page, "1 / 2" in the header; the selected arena's page opens first.
- Test: `tests/unit/test_arena_select_pages.gd`. Capture: with 4 arenas the screen is unchanged.

## Release `v1.6.1` (2026-12-10)

- Tagged on owner request. Turn-signal fix (dark = model glass colour, lit = amber); emulator:
  Ibiza v9 loads in the Garage, 0 SCRIPT ERROR.

## T-031 fix: dark turn signals keep the model's glass colour (2026-12-10)

- Owner: a dark signal should look like clear glass (real Ibiza lamp), not amber. `VehicleLampRig`
  now tints the glass amber only while lit (+ glow) and restores the model's albedo when dark;
  `SIGNAL_OFF_ENERGY` 0. Ibiza pack v9: clear signal glass in the upper outer corner of the lamps.

## Release `v1.6.0` (2026-12-10)

- Tagged on owner request. Contains T-031 (pack turn signals blink while steering).

## T-031 Vehicle packs: turn signals blink while steering (done 2026-12-10)

- Owner request (Ibiza ST pack): model materials `turn_signal_left` / `turn_signal_right` blink
  amber on the steered side (`vfx.turn_signal_steer_min` 0.3, `vfx.turn_signal_blink_hz` 1.5,
  both `local`); dim amber otherwise. Uses the visual's smoothed steer, so PUPPET cars (Guest /
  remote) blink from their estimated steer like the wheels. Visual only, no sim state.
- New `prototype/lamp_rig.gd` (`VehicleLampRig`): reverse lights moved there from
  `prototype_visual.gd` (300-line cap) + turn signals; `Visual.lamps` is public. `_process` no
  longer stops early for wheel-less models (lamps still update).
- Test: `test_vehicle_pack.gd::test_turn_signals_blink_on_the_steered_side` (fixture `signals:`).
  Capture: Ibiza turning right, right rear corner amber, left stays red.
- Android emulator (debug APK): Ibiza v8 (left / right signal materials) loads and shows in the
  Garage, 0 SCRIPT ERROR.

## Release `v1.5.0` (2026-12-10)

- Tagged on owner request. Contains T-027e (library card grid + rendered thumbnails), T-029
  (Garage drag-to-turn, landing sound in sync) and T-030 (pack reverse lights from the model).

## T-030 Vehicle packs: reverse lights from the model's own lamp glass (done 2026-12-10)

- Owner request while converting a downloaded car (Ibiza ST pack on the owner's server): the two
  white box lenses that `PackVisualFit` places from the model bounds floated on the tailgate.
- `prototype_visual.gd`: a surface material named `reverse_light` (on `body` / detachable parts,
  like `taillight`) is the reverse light — glows `REVERSE_LIGHT_COLOR` while reversing, no box
  lenses. Models without it keep the lenses (roster cars and older packs unchanged).
  `_override_material` now returns the shared material.
- Test: `tests/sim/test_vehicle_pack.gd::test_model_reverse_light_material_replaces_box_lenses`
  (fixture `PackFixture` `lamp:` box model); the wheel-less fallback test checks the lenses.
- Conventions documented in `docs/vehicle-library.md` (`body`, `wheel-*`, `paint`, `taillight`,
  `reverse_light`). Captured on desktop: Ibiza pack reversing, inner lamp segments glow, no boxes.
- Android emulator (debug APK): Ibiza pack (with `reverse_light`, roof `mount_trunk`) loads at
  boot and shows in the Garage, 0 SCRIPT ERROR.

## Release `v1.4.1` (2026-12-09)

- Tagged on owner request; signed APK `car-wars-v1.4.1.apk` (version code 1040199). Contains
  T-027d (SERVER dialog: address `ip:port` + API key). T-027e and T-029 came after the tag.

## T-029 Garage: rotate the car by touch + landing sound in sync (done 2026-12-09)

- `GarageTurntableDrag`: drag over the 3D view turns the pedestal (`controls.garage_drag_deg_per_px`),
  short fling on release, auto-spin eases back after `controls.garage_resume_delay_s`.
- Landing sound was late on the phone: the files start within 60 ms, but the stream was loaded
  from disk at touchdown and Android adds ~100+ ms output latency. Now preloaded on spawn and
  started `audio.garage_drop_lead_ms` (120, TUNE) before the predicted touchdown on mobile;
  desktop uses `AudioServer.get_output_latency()`. Test: `test_garage_turntable.gd`.
- Android emulator: hold-drag turns the Crusher ~105° with the finger, auto-spin resumes after
  release, 0 SCRIPT ERROR (sound timing needs the owner's ear on the phone).

## T-027e Vehicle Library card grid + thumbnails rendered from the real model (done 2026-12-09)

- Library screen is a responsive grid of cards (picture, name, base, stats, action + progress);
  a dark placeholder until the server's picture arrives (no more base-car picture).
- `tools/vehicle_packs/render_thumb.py` (Pillow, no GPU): glTF node transforms, base colour x
  texture at UV centre, flat key/fill light, painter's order, soft shadow, transparent PNG.
  `build_catalog.py` uses it when a pack has no thumb.png (picture also goes into the zip); the
  Docker image installs Pillow. The sample pack's old thumb.png was the roster Viper picture, not
  its model - removed. Live capture: `CARWARS_CAPTURE_LIBRARY=live` + URL/KEY env.

## Vehicle library server in Docker (owner request, 2026-12-09)

- `tools/vehicle_packs/server/`: stdlib `server.py` (API key via `X-API-Key` / Bearer, only
  catalog/zip/png paths, rebuilds the catalog from `packs-src/` on change, a failed build keeps the
  last good one), Dockerfile (build context = repo), `docker-compose.yml` + `example.env` laid out
  like picfort-server. Running on the owner's Mac from `~/car-wars-server` (port 8765); checked:
  401 without/with a wrong key, 200 with the key, `.env`/traversal 404, add/remove/broken pack.

## T-027d Vehicle Library server URL + API key in the game (done 2026-12-09)

- Owner request: set the server in the game instead of `project.godot`. `LibraryServer`
  (`user://vehicle_library.cfg`, http(s) only; URL order in-game > debug file > project setting);
  requests carry `Authorization: Bearer` + `X-API-Key` only to the catalog's origin; 401/403 →
  `LIB_UNAUTHORIZED`. Library header SERVER → `LibraryServerDialog` (URL, masked key + SHOW, SAVE
  re-fetches). Tests: `test_library_server.gd`, net_real `test_api_key_required_by_server`, UI
  dialog test; capture `CARWARS_CAPTURE_LIBRARY=server`. Guide: `docs/vehicle-library.md`.
- Android emulator: typed URL + key via SERVER against a local server that answers 401 without
  `X-API-Key`; catalog, thumbnail and pack zip all authorised, pack installed, 0 SCRIPT ERROR.
  Dialog pinned to the top so the phone keyboard does not cover SAVE.

## Release `v1.4.0` (2026-12-09)

- Tagged on owner request; signed APK `car-wars-v1.4.0.apk` (version code 1040099) published by
  `release.yml`. Contains T-027a + T-027b. `car_wars/vehicle_library_url` is still empty, so the
  Vehicle Library shows "not set up yet" until the catalog is hosted (`docs/vehicle-library.md`).

## T-027b Online vehicle library, download & custom cars in the Garage (done 2026-12-09)

- `VehicleLibrary` (HTTP catalog, one zip download at a time capped by `packs.max_download_mb`,
  thumbnails), `LibraryCatalog` (`catalog.json`, pack `format` instead of `min_game_version`),
  `PackArchive` (flat zip whitelist `manifest.json` / `model.glb` / `thumb.png`, PNG + glb magic
  checks), `PackInstaller` (sha256, staging, atomic replace, a failed update keeps the old version).
- UI: `VEHICLE LIBRARY` in the Garage header → `VehicleLibraryScreen` (DOWNLOAD / INSTALLED /
  UPDATE / UPDATE THE GAME, progress + cancel, offline / not-set-up messages, EN + PL); Garage
  lists packs after the roster with a `DOWNLOADED` badge and `DELETE` (confirm). Garage split:
  `GarageCarousel`, `GaragePacksUi`. Packs hidden in 2P (`include_packs`) until T-027c.
  `SceneRouter` scans installed packs at boot (`[packs] <id> loaded/rejected`).
- `car_wars/vehicle_library_url` in `project.godot` (empty until the owner hosts it); debug
  override `user://vehicle_library_url.txt`. Owner guide: `docs/vehicle-library.md`; builder:
  `tools/vehicle_packs/build_catalog.py` (same limits, fails on any problem).
- Tests: `test_vehicle_library.gd`, `test_vehicle_library_ui.gd`, `net_real/test_vehicle_library_http.gd`
  (local `TinyHttpServer`: catalog → zip → install; damaged / unreachable). `test_solo_flow.gd`
  card count now follows `car_ids()` (a dev machine may have packs installed).
- Emulator (debug APK, local `http.server` at `10.0.2.2:8765`), confirmed 2026-12-09: catalog +
  thumbnail load, DOWNLOAD installs `dune_buggy`, relaunch logs `[packs] dune_buggy loaded`, Garage
  shows it (badge, own stats, DELETE) and a solo match runs with it (HUD "Dune Buggy", 2 Special
  charges, 0 `SCRIPT ERROR`). A first attempt left 0-byte files because the emulator was killed
  right after the install (not flushed to disk): the boot scan rejected it ("manifest.json missing")
  and the library offered DOWNLOAD again, which repaired it.

## T-027a Vehicle pack format, runtime `.glb` loader & dynamic `VehicleRegistry` (done 2026-12-09)

- **ADR 0023 accepted** (owner, 2026-12-09): packs come only from the owner's server, are data
  only, pick an existing Special and chassis type; 2P sends the physics, a peer downloads the model.
- `PackManifest` (format 1, `pack.<id>`), `PackLoader` (`user://vehicle_packs/<id>/`, folder = id,
  `packs.max_glb_mb` / `max_triangles` / `max_texture_px`, `GLTFDocument` from buffer), physics in
  `TuningConfig.packs` (`TuningPackOverlay`: template `vehicles.prototype.*` ranges, all-or-nothing,
  outside `sim_*_hash`, own `pack_hash`), `VehicleRegistry` pack entries on a roster base.
- `PackVisualFit`: model in `Visual/Model`, nose -Z, scaled to `2 * half_length_m`, on the ground;
  mount markers mapped from the base model's bounds to the pack's; base MG + muzzle when missing;
  reverse lenses at the model's rear. `damage_rig.gd`: wear overlay for models without `body`.
  Pack engine / garage-drop sounds = base car (`AudioCatalog`).
- Tests: `test_vehicle_pack.gd` (unit + sim: drives with own mass/collider, wheel-less box model,
  limits and bad packs). Look: `tests/capture/vehicle_pack_capture.tscn` (Bruiser, Kenney-style pack
  on Bruiser, box pack on Viper). Emulator: debug APK boots, 0 `SCRIPT ERROR`.
- Not yet: no caller scans packs at boot and no UI/2P (T-027b / T-027c); no loopback test because
  2P support is T-027c. A box-shaped model keeps side mounts inside its body (bounds mapping only).

## 2P crash fix, splash bar, bigger menu, face-cam tap (owner requests, 2026-12-08, `v1.3.2`–`v1.3.3`)

- **Release crash on Nearby disconnect:** the plugin method `disconnect` clashed with
  `Object.disconnect(signal, callable)`; the release template called it with 0 args and aborted
  (`CowData` index). Renamed to `disconnectNearby()` (plugin + `android_bridge.gd`, networking spec).
  Found by symbolizing the tombstone with Godot's official release-template debug symbols.
- **Boot splash bar:** overlay uses `STRETCH_COVER` like the project splash; track anchors set far
  sides first so `set_anchor_and_offset` does not clamp them.
- **Title menu ~25% bigger** (card, title, tagline, buttons); `01-title-menu.png` refreshed.
- **Face-cam 2P:** opens on the opponent's camera once they join; a tap on the PiP (or the collapsed
  button) flips opponent/self; touch-emulated mouse events are ignored so one tap = one flip
  (`FaceCamMode.toggle_view`, ADR 0020 amendment, `test_face_cam.gd`).

## 2P flow: connect first, then pick (owner request, 2026-12-06)

- Title **2P WIRELESS** opens the lobby directly (Host / Find Host). Once connected both phones open
  the solo Garage as an overlay (`LobbyPickFlow`, transport stays up); the Host then picks the arena
  on Arena Select (`for_2p`), the Guest picks only the car. Confirming = READY; the lobby panel is a
  read-only waiting screen with **◀ CHANGE PICK**. `SceneRouter` no longer routes 2P via Garage.
- Tests: `test_lobby_session.gd` (`test_2p_title_opens_lobby_first`,
  `test_connect_then_host_picks_car_and_arena`, `test_guest_picks_car_only`).

## T-025 Audio polish, ElevenLabs SFX, Guest haptics & `v1.0.0` release prep (done 2026-12-06)

- **ElevenLabs SFX additions (ADR 0022):** generated 5 new combat/feedback sounds via
  `tools/assets/sfx/generate_elevenlabs.py` and committed with `.import` files:
  `spc_compactor_crush.mp3`, `incoming_alarm.mp3`, `ui_denied.mp3`, `countdown_beep.mp3`,
  `countdown_go.mp3`.
- **AudioDirector & AudioMix:** extracted `game/sim/audio_mix.gd` (keeping `audio_director.gd` at
  297 lines); added smooth slow-mo music ducking (`audio.slowmo_music_duck_db`, default `-10 dB`)
  alongside `AudioServer.playback_speed_scale = Engine.time_scale`, `INCOMING!` radar alarm +
  `incoming_heartbeat` haptic pulsing (`audio.incoming_beep_interval_s`) driven by `Authority`
  snapshot `MISSILE_LOCKED_WARNING` & mortar fire, Compactor crush SFX, denied SFX, and round-start chime.
- **Guest haptics parity (`HapticsDirector`):** Guest receives full `weapon_recoil` (`weapon_fired`
  / `special_fired`), `compactor_crunch`, `incoming_heartbeat`, `denied_blip`, `gear_tick` (pickup),
  and `ko_rumble` (`hit_confirmed` KO) from replicated `combat_event`s and snapshots — zero Guest-only paths.
- **Screenshots & 2P sign-off playbook:** refreshed all 6 README PNGs via `./scripts/capture-screenshots.sh`
  (inspected `04-rooftop-compactor-slowmo.png`, matches look target); wrote
  `docs/playbooks/verify-2p-wireless.md` for the owner's `v1.0.0` two-phone & Obtainium upgrade check.
- **Tests:** `tests/unit/test_audio_and_haptics_t025.gd`; full `./scripts/verify.sh` green.
  **Report:** ready to tag `v1.0.0` after the owner's two-phone sign-off (never tagged by agent).

## T-024 Nearby production polish + adaptive degradation (done 2026-12-06)

- **Adaptive degradation ladder (`specs/networking.md §5.1`):** `LinkDegradation` (`game/net/link_degradation.gd`)
  steps `0 → 1 → 2 → 3` on sustained RTT p95 `> net.nearby_degrade_rtt_ms` (150 ms) or drop rate
  `> net.nearby_degrade_drop_pct` (5%) over `net.nearby_degrade_hold_s` (2 s), capping rates
  `30 → 20 → 15 Hz` and Host snapshot projectiles `16 → 8 → 4`, and recovers step-by-step after
  `net.nearby_recover_hold_s` (6 s) with cadence-overhead compensation so 15 Hz throttling never
  traps recovery. Mirrored between Host and Guest via `NetCodecReliable.TYPE_LINK_QUALITY`;
  `WirelessLobby` shows localized `"Connection degraded"` while degraded.
- **Nearby plugin hardening & OEM UX (`android-plugin/`):** split `AndroidSystemChecks.kt` +
  `NearbyErrorMapper.kt` out of `CarWarsNearbyPlugin.kt` (now 283 lines); added `sessionGeneration`
  guards and active-state cleanup in `NearbyController.kt`, multicast-lock pause/resume handling
  (`app_resumed` signal), `getNearbyAvailability()`, `openAppSettings()`, `openLocationSettings()`,
  and `setNearbyMaxInFlight()`. `LobbyOemHints` (`game/ui/lobby_oem_hints.gd`) surfaces localized
  EN+PL hints & action buttons (BT off, Location off, perms denied, GMS update, Nearby disabled,
  empty-list-after-failure) and exposes structured `net_diag` counters (degraded stages, drops,
  stale packet drops, reconnect attempts, FSM errors) in `COPY FOR AI`.
- **Visual check:** `wireless_lobby.tscn` captured with `capture-scene.sh` and verified clean
  against the shared UI theme / look target (no overlap, crisp hierarchy).
- **Tests:** `NearbyErrorMapperTest` (JUnit 5), `tests/unit/test_link_degradation_and_oem.gd`,
  `tests/sim/test_loopback_degradation_and_soak.gd` (loopback step-down + recovery + 35-cycle
  connect→match→rematch soak). Full `./scripts/verify.sh` green (149 unit, 129 sim, 15 net_real,
  Kotlin AARs, debug APK + manifest). **Waiting for owner:** 10 consecutive connect→match→rematch
  cycles on two phones incl. one deny-then-grant permission run.

## 2P "Host → Back" force-close fix (2026-12-05, owner request)

- **Owner report:** 2P Wireless → Hostuj → Wyjdź force-closes; the pasted `COPY FOR AI` had no
  crash section. Cause of the missing section: the phone ran **v0.3.3**, which predates the
  plugin `CrashReport` handler (shipped in v0.4.0) — and the crash is **native** anyway.
- **Reproduced on the API 37 emulator with the published v0.3.3 APK:** `FATAL: Index p_index = -2
  is out of bounds (size() = 0)` (`cowdata.h:193`) → SIGTRAP in `libgodot_android.so` on the
  render thread, tombstone written. Only with **Nearby advertising active**; LAN-only hosting
  survived. Trigger: `SceneRouter._swap_to` did `remove_child(old)` **mid-input-stack**, so the
  old screen's `_exit_tree` re-tore-down live transports while the tree was processing.
- **Fix (HEAD):** `_swap_to` only `queue_free`s the old screen (safe end-of-frame removal);
  the lobby / NetSpike Back handlers teardown now and `call_deferred("goto_title")` a frame
  later. **Verified against the real crash:** v0.3.3 + these two changes rebuilt as a debug APK
  → Host (Nearby + Wi-Fi) → Back returns to Title with zero engine errors (was SIGTRAP).
  v0.4.0 release APK on the emulator: Host → LEAVE → BACK and FIND HOST → BACK both clean.
- **Tests:** `tests/net_real/test_host_leave.gd` (5: lobby host→leave, host→back frees scene,
  host→back→title, scan→back→title, spike host→leave). **Owner step:** update to v0.4.0+ via
  Obtainium (or the next release) and re-run Host → Wyjdź.

## T-023 LAN discovery + 1-tap Shared 2P Lobby (done 2026-12-05)

- **Players get a real lobby:** `WirelessLobby` (`ui:lobby.nearby`) replaces the T-008c debug spike
  in `SceneRouter.goto_multiplayer`. **Owner correction:** car & arena are picked on the SAME
  screens as solo — Title → Garage 3D → Arena Select (`for_2p`: no bot difficulty, "In 2P the
  Host's arena applies", "TO LOBBY ▸") → lobby; the lobby shows both cars (P1/P2 paint swatches,
  mirror matches allowed) and the Host arena read-only. 1-tap Host / Join with the deduped
  Nearby + Wi-Fi list (`HostFinder.join_target` prefers LAN), Join-by-IP with the `10.0.2.2`
  emulator hint, empty-list guidance after `net.host_list_empty_after_s` (Retry / Help).
  Both READY → Nearby bandwidth gate (`LobbyGate`: HIGH or
  `net.nearby_upgrade_wait_s`, "Optimizing connection…" on both phones) → auto `match_start` →
  `NetBattle` Best-of-3 → Rematch / Leave. `net_spike` stays the Sandbox debug entry.
- **Session:** `MatchSession` gained `set_car` / `set_ready` / `auto_start` / `lobby_changed` and
  replicates `optimizing` in `lobby_state`; auto-rematch on both votes. Guest engine audio now
  follows slot 1 (`BattleScene.follow_audio`, T-022 follow-up). 22 new EN+PL `LOBBY_*`/`ARENA_*` strings.
- **Discovery:** `LanDiscovery` unicast `127.0.0.1` + ephemeral-port test mode (`bound_port`);
  Host stops advertising on both transports at the first `peer_connected`.
- **Tests:** `unit/test_lobby_session.gd` (8, incl. the three gate paths on a synchronous fake
  Nearby transport and the 2P Garage → Arena Select → Lobby flow) + `net_real/test_lan_discovery.gd`
  (3: unicast discovery/expiry, discovery → 1-tap ENet join → auto-start, double-Host guard).
  Full `verify.sh` green (144 unit + 127 sim + 7 net_real). Captures `.captures/lobby-*.png`
  (6 states) + `arena-2p.png` inspected.
- **Waiting for owner:** phone ↔ Mac / two-phone same-Wi-Fi discovery + 1-tap match playthrough.

## T-022 Full 2P match integration (done 2026-12-05)

- **Reliable control codec** (`net_codec_reliable.gd`): typed `hello` / `lobby_state` / `match_start`
  / `reject` / `rematch_vote` / `leave_lobby` with validation + int/bool normalization, non-zero hex
  `match_id`, 30 000 B cap (`test_net_protocol_guards.gd`, 5 tests).
- **`MatchSession`** (`game/net/match_session.gd`): `hello` (protocol + tuning hashes) + `lobby_state`
  handshake, Host-chosen arena, `match_start` with `sim`-only `tuning_diff` + `sim_config_hash`.
  BOTH sides `Tuning.begin_session(diff)` (Host: own diff = identical values + `sim` read-only;
  Guest: defaults + Host diff in memory, overrides file untouched), hash verified, `reject` on
  mismatch; `rematch_vote` → fresh `match_id`; teardown restores own `sim` overrides. Handshake
  re-sent on `peer_connected` (real LAN/Nearby connect asynchronously).
- **2P on the Host's arena (owner request):** `NetBattle` (`game/net/net_battle.gd`) launches a real
  Best-of-3 `BattleScene` from `match_start` (replaces the T-013b sandbox duel); `NetSpike` Host picks
  the arena (`ArenaBtn`) + `StartBtn`, Guest waits, rematch button on match over; `NetHostList` widget
  keeps `net_spike.gd` ≤ 300 lines. New EN+PL strings (`NET_ARENA`, `NET_START_MATCH`, `NET_REMATCH`, …).
- **Tests:** `test_multiplayer_match.gd` (lossy loopback 80 ms/20 ms/5 %: full Best-of-3, identical
  round results, Compactor on the Guest car, mirrored KO slow-mo, session tuning + untouched overrides
  file, rematch, wrong-hash reject / stale `event_seq` / foreign-`match_id` snapshot guards);
  `test_lan_match_session.gd` (real localhost ENet join-by-IP: handshake, arena adoption, session
  tuning, KO round parity, rematch). Full `verify.sh` green (136 unit + 127 sim + 4 net_real).
- **Follow-up (T-023):** 2P lobby UI (ready toggles, both-peer car/arena pick) on `lobby_state`;
  Guest audio re-follow to slot 1; windowed two-instance playthrough as owner/desktop smoke.

## Hard-crash collection + double-Host guard (2026-12-05, owner request)

- **Owner report:** pressing **Hostuj twice** on 2P Wireless force-closes the app. Guard added in
  `NetSpike`: a second Host press while already advertising is a **no-op** (no teardown/re-bind of
  the live ENet/Nearby transports); extra taps during a pending permission request are ignored.
  Regression: `tests/net_real/test_host_double_press.gd` (double press keeps the same listener;
  after Leave a fresh press hosts again). The exact crash stack still needs a phone report (below).
- **Crash reporting (docs/debug-protocol.md §7):** plugin `CrashReport.kt` installs an uncaught-
  exception handler in `onMainCreate` that writes `crash_<ts>.txt` (thread, device, plugin version,
  full stack) into the pullable `bug_reports/` dir **before the process dies** (release builds too,
  newest 20 kept, previous handler chained). `COPY FOR AI` now appends the newest crash file under
  `## Last hard crash (previous session)`. New **`./scripts/pull-crash-report.sh`** collects crash
  files + newest report pair + `logcat -b crash` + tombstones (rooted emulator; production phone:
  `adb bugreport`). JUnit: `CrashReportTest.kt` (format, null message, rotation keeps 20).
- **Owner note:** the 2P wireless duel currently runs in the sandbox (T-013b spike); a match on the
  **host-chosen arena** arrives with **T-022** (`match_start` carries arena + cars + seed).

## Pause "Change controls" submenu (2026-12-04, owner request)

- New shared **`ControlsSubmenu`** (`game/ui/controls_submenu.tscn` + `.gd`): steering toggle
  (`Steering: Tilt / Stick`, writes `controls.tilt_enabled` through `Tuning.set_value` + immediate
  save, live `tuning_changed` so the controller swaps slider/stick zones) and **Re-center tilt,
  enabled only while tilt steering is on** — re-centering a disabled tilt is meaningless.
- Both pause menus now open it as a second page via **Controls ▸** (`PAUSE_CONTROLS`):
  battle `PauseMenu` (its always-active Re-center button is gone) and `SandboxPause` (its inline
  Tilt / Re-center buttons moved into the submenu; `tilt_requested` / `set_tilt_enabled` removed,
  the submenu self-refreshes on `tuning_changed`). Back returns to the main page; re-opening the
  panel always starts on the main page. Re-center still calibrates + resumes via the existing
  `recenter_requested` signal.
- EN + PL strings added (`PAUSE_CONTROLS`, `CONTROLS_TITLE`, `CONTROLS_BACK`); steering labels
  reuse `SANDBOX_STEER*`.
- **Tests:** `tests/unit/test_controls_submenu.gd` (4: gated re-center both ways, toggle writes
  Tuning + `tilt_toggled`, intents, PL labels + external refresh); updated
  `test_battle_hud.gd` (submenu navigation + gating + keys) and `test_sandbox.gd` (toggle through
  the real submenu buttons). Captures inspected: `.captures/controls-{battle-on,battle-off,sandbox-on}.png`
  (`tests/capture/{pause_controls,pause_controls_off,sandbox_controls}_capture.tscn`) — disabled
  Re-center visibly greyed with tilt off, identical submenu look in both pauses.

## T-021 Automated `README.md` Screenshots (`v0.3.0` milestone) (done 2026-12-03)

- **`capture_readme_screenshots.tscn` + `.gd`** (`game/tests/capture/`) and
  **`scripts/capture-screenshots.sh`**: deterministic windowed (`1280x720`, `--rendering-method mobile`,
  `--fixed-fps 60`) generator producing all 6 README screenshots (`01-title-menu.png`,
  `02-garage-crusher.png`, `03-desert-sky-mortar.png`, `04-rooftop-compactor-slowmo.png`,
  `05-scrapyard-bass-quake.png`, `06-tuning-and-debug.png`) with size (≥ 20 KB) and single-color
  validation.
- Updated `README.md` screenshot table with `<img>` tags for all 6 generated PNGs; visually
  inspected every PNG. Completes Phase 4 (`v0.3.0`).

## T-020 3D Turntable Vehicle Garage, Arena Select & Scene Router (done 2026-12-03)

- **`GarageScreen`** (`game/ui/garage_screen.tscn` + `.gd`, `ui:garage`): `SubViewport` 3D rotating
  turntable showing all 4 roster cars (`crusher`, `interceptor`, `bruiser`, `viper`) in P1 trim,
  live stat bars from active `TuningConfig` (Armor, Speed, Handling, Weight), Special name &
  description, `TUNE` button.
- **`ArenaSelectScreen`** (`game/ui/arena_select_screen.tscn` + `.gd`, `ui:arena_select`): one card
  per `ArenaRegistry` arena (Desert Canyon, Scrapyard Ring, Rooftop Helipad, Prairie Farm) + bot
  difficulty selector (`Easy / Normal / Hard`).
- **`SceneRouter`** (autoload `game/ui/scene_router.gd`): complete Solo navigation loop
  (`Title → Garage → Arena Select → Battle → Results → Rematch / Title`), plus Settings, Sandbox
  and 2P Wireless; resets `Engine.time_scale`, cancels slow-mo and unpauses on every transition;
  `run/main_scene` set to `res://ui/title_screen.tscn`.
- **Tests & captures:** `test_solo_flow.gd` (full Title → Rematch loop verifying zero orphan nodes);
  captured and visually inspected all 4 cars in Garage and all 4 cards in Arena Select.

## T-019 `ProfileStore`, EN+PL `strings.csv`, Title, Settings & Results UI (done 2026-12-03)

- **`ProfileStore`** (`game/core/profile_store.gd`, pure `RefCounted`): atomic save (`*.tmp` +
  rename) to `user://profile.json`, `schema_version = 1` + `migrate()` (v0 → v1), corrupted-file
  recovery to defaults, `apply_locale()` (`auto`/`en`/`pl`), win/loss stats, and single-source-of-truth
  helpers writing local `TuningConfig` keys (`controls.gyro_max_tilt_deg`, `controls.tilt_enabled`,
  `controls.debug_gestures`) with zero duplication.
- **Complete EN + PL `strings.csv`** (`game/translations/strings.csv`): menus, vehicles, weapons,
  Specials (`SPC_*`), arenas, bot difficulties, HUD, `TUNE`/`DBG` chrome, permission/disconnect/reject
  messages (100% EN+PL coverage).
- **Screens (`game/ui/`):** `TitleScreen` (`ui:title`), `SettingsScreen` (`ui:settings`),
  `ResultsScreen` (`ui:results`) — safe-area aware, live EN/PL refresh, consistent `carwars_theme.tres`
  look. Captured and visually inspected in both `en` and `pl` with `capture-scene.sh` (zero clipped
  Polish strings).
- **Tests:** `test_profile_and_i18n.gd` (6 unit: defaults & atomic roundtrip, corruption recovery,
  v0→v1 migration, single-source-of-truth tuning helpers, 100% EN/PL CSV coverage, screen translations).

## T-018 Waypoint Solo AI Bot (`Easy / Normal / Hard`) (done 2026-12-03)

- **`BotPerception`** (`game/sim/bot/bot_perception.gd`): LOS raycast to opponent, nearest ready
  pickup by kind (`repair`, `special`, `crate`), missile lock check, active Sky Mortar ring threat
  detection (from `Authority.sim_event` `weapon_fired.target_pos`), and forward ground-probe drop
  edge avoidance.
- **`BotSteering`** (`game/sim/bot/bot_steering.gd`): A* waypoint pathing via `WaypointPath`,
  inward edge avoidance, `RECOVER` reverse steering, and human-identical `PlayerInput` generation
  (zero physics cheating).
- **`BotBrain`** (`game/sim/bot/bot_brain.gd`): `Difficulty { EASY, NORMAL, HARD }` and state
  machine (`SEEK_PICKUP / CHASE / ATTACK / EVADE / RECOVER`) driven by `bot.*` tuning keys
  (`bot.stuck_s`, `bot.repair_hp_ratio`, `bot.<difficulty>.{reaction_s,aim_noise_deg,special_chance,dodge_chance,top_speed_scale}`)
  with `SimClock` reaction/stuck timers and match-seeded aim noise.
- **Wiring:** Solo `BattleScene` uses `BotBrain` in `TARGET_SLOT` (`bot_difficulty` export,
  default `NORMAL`); Sandbox `TUNE` bar `TOGGLE BOT AI` wired in `sandbox_vehicles.gd`.
- **Tests:** `test_waypoint_path.gd` (3 unit: A* shortest path & one-way edges, disconnected/unknown
  handling, all 4 arenas strongly connected); `test_bot_matches.gd` (2 sim: Bot vs Bot completes on
  `desert_canyon`, `scrapyard_ring`, `rooftop_helipad` with no bot stuck > 5 s; Hard beats Easy in
  **16/20 (80%)** seeded matches in ~18 s wall time).

## T-017b Battle HUD & Pause menu (done 2026-12-03)

- **`BattleHud`** (`game/ui/hud/battle_hud.tscn` + `.gd`, `hud:battle`) composed from sub-scenes:
  - `HudTopBar` (`hud_top_bar.tscn` + `.gd`): mirrored HP bars with delayed drain + real-time
    damage flash, live timer (red in Sudden Death), Best-of-3 round pips, flashing `INCOMING!` /
    `RAKIETA!` warning (from `SnapshotState.Flag.MISSILE_LOCKED_WARNING` and opponent Sky Mortar
    `weapon_fired`), and scale-punching countdown (`3-2-1-GO!`) / `K.O.!` / `SUDDEN DEATH` / round
    outcome banners.
  - `EdgeArrow` (`edge_arrow.gd`): off-screen opponent directional chevron + distance in metres
    pinned inside `safe_area`.
  - Golden Special button with charge pips (`● ○`), real-time pulse when charged, rect fed to
    `TouchZones`; weapon card with pickup pop + `EMPTY` flash; `DriveControls` + `FaceCamPip`.
- **`PauseMenu`** (`game/ui/pause_menu.tscn` + `.gd`, `ui:pause`): Resume, Re-center tilt, `TUNE`,
  `COPY FOR AI`, Music toggle/track, Quit; `PROCESS_MODE_ALWAYS`, overlay-only in 2P.
- Wired into `BattleScene` and `Sandbox`; EN + PL translations added to `strings.csv`.
- **Tests & capture:** `test_battle_hud.gd` (3 unit: HP/drain, loadout/pips, snapshot + mortar
  `INCOMING!`, countdown/KO banner, `TouchZones.special_rect`, PauseMenu signals, EN+PL keys);
  captured countdown & fighting states of `battle_scene.tscn`.

## T-017a Best-of-3 `MatchController`, round rules & battle scene (done 2026-12-03)

- **`RoundRules`** (`game/sim/match/round_rules.gd`): pure `RefCounted` Best-of-3 rules — KO winner,
  timeout by HP percentage, Sudden Death trigger (`match.sudden_death_s`, damage × `match.sudden_death_dmg_mult`),
  drawn round (no pip), 5-round cap (`match.max_rounds`), and total-damage tiebreak.
- **`MatchController`** (`game/sim/match/match_controller.gd`): authority-guarded state machine
  (`IDLE → COUNTDOWN → FIGHTING → SUDDEN_DEATH / TAKEDOWN_WAIT → ROUND_OVER → MATCH_OVER`),
  `3-2-1` on `RealClock` (cars `FROZEN`, orientation lock, tilt neutral captured at `1`), `match.round_s`
  on `SimClock`, waits for Takedown slow-mo before `round_over`, snapshot writer/reader for
  `match_phase`, `round_index`, `round_time_ms` and `Flag.FROZEN` (bit 10), Solo vs 2P pause,
  and `start_from_net(match_start)` hook for T-022.
- **`BattleScene`** (`game/ui/battle_scene.tscn` + `.gd`, `ui:battle`): hosts any `ArenaRegistry`
  arena + 2 `VehicleRegistry` cars + `CombatRig` + `MatchController` + `hud_sample` + Pause.
- **Tests & capture:** `test_round_rules.gd` (5 unit), `test_match_flow.gd` (3 sim: KO Takedown not
  cut short + Best-of-3, Sudden Death ×2 damage, Solo vs 2P pause), `test_loopback_match.gd` (Guest
  `round_start`/`round_over`, score parity, prop/pickup reset on new `round_index`); captured and
  verified `res://ui/battle_scene.tscn` on `Desert Canyon`.

## ElevenLabs SFX & Arena Music Pipeline (2026-12-03, owner request, ADR 0022)

- Added `tools/assets/sfx/generate_elevenlabs.py` (reads `ELEVENLABS_API_KEY` from
  `~/.config/carwars/elevenlabs.env`, trims leading silence, normalizes loudness, crossfades loops
  in `ffmpeg`, outputs committed `.mp3` files into `game/assets/generated/sfx/`).
- Generated **29** commercial-licensed audio assets in the 1970s vehicular combat vibe:
  - **5 seamless per-car engines** (`engine_{prototype,crusher,interceptor,bruiser,viper}.mp3`),
  - **realistic car body impacts** (`impact_{light,heavy}_{0,1}.mp3`), **suspension landing thuds**
    (`suspension_land_{0,1}.mp3`), **water splash** (`water_splash.mp3`),
  - **all 6 weapons** (`wpn_*.mp3`), **all 4 Specials** (`spc_*.mp3`), **boost ignition**,
    **explosions**, **KO slow-mo bass boom**, **pickup crate**, **guardrail break**,
  - **1970s desert funk-rock arena soundtrack loop** (`music_arena.mp3`, 20 s stereo crossfaded).
- Wired into `AudioCatalog` + `AudioDirector` with `audio.music_volume_db` and
  `audio.sfx_volume_db` (`local` scope in `TUNE → Audio`). Any sound flagged during phone playtests
  is refined via `generate_elevenlabs.py --only <name> --force`.

## T-016b Prairie Farm arena (done 2026-12-02)

- **`arena:prairie_farm`** (`arenas/prairie_farm/` + existing `assets/look/farm_palette.tres`,
  ADR 0017): 124 × 124 m 1970s Midwest farm in late afternoon light with 2 × `barn.tscn`
  drive-through red barns (central barn holding the Golden Crate, off-axis NE barn), 3 ×
  `water_pool.tscn` shallow slowing ponds placed across the fastest lines, 2 opposing earthen jump
  berms + ramps, silos, windmills, hay bales, ranch-fence perimeter over `wall.tscn` collision, 14
  barrels + 2 gas pumps (16 props), and 24 waypoints (door-to-door through both barns, around the
  ponds, and over both ramp + jump berms).
- Registered in `ArenaRegistry` (`PRAIRIE_FARM`) + EN/PL name in `strings.csv`.
- **Tests:** extended `tests/sim/test_all_arenas.gd` to validate all 4 arenas, drive every directed
  waypoint edge of Prairie Farm, and run a 10 s drive across all 4 arenas; `test_water.gd`,
  `test_loopback_water.gd` and `test_barn.gd` stay green.
- **Look & camera:** captured wide, chase entering + inside the central barn (`ChaseCamera`, zero
  roof clipping), and splash through the south pond (`tests/capture/prairie_*.tscn` →
  `.captures/t016b-*.png`). Distinct late-afternoon green/red farm look vs Desert Canyon, Scrapyard
  Ring and dusk Rooftop Helipad.

## T-016 Scrapyard Ring & Rooftop Helipad arenas (done 2026-12-02)

- **`arena:scrapyard_ring`** (`arenas/scrapyard_ring/` + `assets/look/scrapyard_palette.tres`):
  124 × 124 m industrial scrapyard with a sunken central pit at `y = 0` (Golden Crate ringed by 8
  barrels), 4 wide entry ramps (`9 × 2.4 × 14 m`), raised concrete perimeter ring at `y = 2.4` with
  4 Boost Pads, 8 shipping-container cover blocks (+ 2 stacked), 4 `?` crates, 2 repair pads, 18
  props, industrial skyline scenery (containers, chimneys, water tower, tanks), and 25 waypoints
  (ramp + 4 diagonal pit-drop jump links).
- **`arena:rooftop_helipad`** (`arenas/rooftop_helipad/` + `assets/look/rooftop_palette.tres`):
  116 × 116 m dusk skyscraper roof over an open drop (`FallOffZone` at `y = -15`, `setup_hazards`),
  raised central `H` helipad (Golden Crate, N/S ramps, E/W drop-offs), 4 inward corner ramps, 4
  HVAC blocks, 2 penthouses, **28 breakable perimeter guardrails** + 12 barrels (40 props total),
  dusk city skyline silhouettes, and 21 waypoints.
- Registered both in `ArenaRegistry` (`SCRAPYARD_RING`, `ROOFTOP_HELIPAD`) + EN/PL names in
  `strings.csv`.
- **Tests:** `tests/sim/test_all_arenas.gd` — validates all 3 arenas against the §7.1 contract,
  drives every directed waypoint edge on Scrapyard Ring and Rooftop Helipad, verifies Rooftop
  guardrail break + fall-off + `-35 HP` + nearest-spawn respawn + invulnerability, and runs a 10 s
  drive on all 3 arenas without physics anomalies.
- **Look:** 3 poses captured per arena (`tests/capture/{scrapyard,rooftop}_{overview,spawn,center}.tscn`
  → `.captures/t016-*.png`): hazy ochre-grey industrial Scrapyard and violet-coral dusk Rooftop
  with city skyline are clearly distinct from Desert Canyon's golden red-rock palette and silhouette.

## T-015 Arena builder, props, waypoints, `ArenaRegistry` & Desert Canyon (done 2026-12-02)

- **Data-driven arenas:** `arenas/layout_schema.gd` (`LayoutSchema`: §7.1 contract validation —
  size, 2 spawns, pad counts / ids, ≤ 48 unique props, terrain, prefabs, scenery, ≥ 16 waypoints,
  ramp + jump links, strongly connected graph), `arenas/arena_builder.gd` (`ArenaBuilder`: ground,
  box / ramp wedge / cylinder terrain on `world`, prefabs, visual scenery; spawns, pad / prop specs,
  waypoints; graph debug draw), `arenas/arena_registry.gd` (`ArenaRegistry`).
- **`arena:desert_canyon`:** central rock plateau (Golden Crate) with N / S ramps and E / W drop-off
  jumps, 4 sandstone pillars, 2 rock blocks, 16 barrels in clusters, 2 gas pumps hiding pads,
  4 crate / 2 repair / 2 boost pads, point-symmetric for fair spawns; mesas / buttes / spires around.
  Playable once T-017a's battle scene loads arenas from `ArenaRegistry` (no menu entry yet).
- **Props:** barrels now sit on `props` only — a car drives *into* one and any touch detonates it
  (never a wall); gas pumps stay solid. New `BreakableGuardrail` (solid when slow, broken before
  contact at `weapons.guardrail_break_speed_mps`, or by damage) and `FallOffZone` (-35 HP, nearest
  spawn, 1 s invulnerability, event `fall_off_respawn`). `CombatRig.setup(..., prop_specs)` builds
  any arena's props. Twin Plasma / Star Cannon now hit barrels and rails (`props` in their mask).
- **Guest fix:** a late snapshot older than a `prop_destroyed` event can no longer resurrect the prop
  for a moment (and replay its blast).
- **Bots:** `sim/bot/waypoint_path.gd` (A*) + `waypoint_follower.gd`; a sim test drives **every
  directed edge** (52) of Desert Canyon with the prototype and is proven to fail on an impossible edge.
- **Tests:** `test_desert_and_props.gd` (contract + validation, every edge, barrel touch without
  slowing, chain AoE, Bass Quake, guardrail slow / fast, fall-off incl. KO and Crusher with victim,
  reset), `test_loopback_props.gd`. Look: `tests/capture/desert_canyon_{overview,spawn,plateau,waypoints}.tscn`
  — reads as a desert canyon (mesas on the horizon, container walls, striped sandstone).

## T-014 Interceptor, Bruiser, Viper & Specials (done 2026-12-02; waiting for owner: phone feel)

- The 3 cars and Specials were already built ahead of this task (commit 8f4af44 and follow-ups);
  T-014 closed the gaps against the brief:
  - **Charges:** Interceptor and Bruiser now carry 2 Special charges (were 1).
  - **Twin Plasma:** numbers moved to tuning (`weapons.twin_plasma_*`, aim assist 16° → 15°); the
    beams were drawn only on the Host — now every peer draws them from `special_fired`.
  - **Swarm Storm:** own damage `weapons.swarm_storm_damage` = 8 (was the Rocket Salvo's 12 → 72
    total = 85 % of the Viper's 85 HP), per-rocket lock `±swarm_storm_lock_deg` (45°), turn rate
    `swarm_storm_turn_rate_deg`, hits tagged `spc:swarm_storm`.
  - **Bass Quake:** full damage inside `bass_quake_full_radius_m` (6 m), then falloff; props via the
    `destructible_props` contract (duck-typed, documented in `game/sim/AGENTS.md`).
  - **Balance guard:** `weapons.compactor_damage` 60 → **58** (60 was 70.6 % of the lightest car).
  - Every Special requests Heavy Impact slow-mo once per activation that hits.
  - **Interceptor P2 trim:** its jet-black signature paint was identical for P1 and P2; P2 is now
    black tinted 45 % toward the P2 petrol blue (`FIXED_P2_TINT`).
- **Fixed — pooled explosions started at their last position:** with physics interpolation on, a
  reused `Explosion` slid from its previous spot (fireball / debris at the rig origin). Affected KO
  wrecks, props, Star Cannon and (since T-013b) every blast. `ExplosionPool.spawn` now resets it.
- **Tests:** `test_roster_specials.gd` (trims, Special per car, charges, 35–70 % balance guard,
  point-blank damage + push, props contract with zero / near / far members),
  `test_loopback_specials.gd` (Guest beams / rings / rocket nodes, HP equal, re-converged < 0.5 m
  300 ms after the push). Look: `tests/capture/roster_specials_capture.tscn`.
- **Owner step:** drive each of the 3 cars in the sandbox (`TUNE → CAR`) and fire its Special; say
  if the Swarm (now 48 max) or Compactor (58) feel too weak, or the P2 Interceptor tint too subtle.

## T-013b 2P combat vertical slice (done 2026-12-02, ready to tag `v0.2.1`; waiting for owner: two-phone checklist)

- **Combat sandbox over LAN / Nearby** (`ui/net_spike`): each player picks a car (`YOUR CAR ▸`, any
  `VehicleRegistry` id, mirror allowed); picks swap as reliable `car_pick` and the sandbox starts on
  the peer's pick. Pickups, all 5 Standard Weapons, Golden Crate, Compactor and slow-mo are live.
- **Fixed — the Guest could not shoot:** the Host never ran slot 1's fire / Special / weapon cycle
  (`Sandbox` skips slot 1 in HOST mode). `HostSession` now emits `guest_input_applied(input, prev,
  dt)` and NetSpike feeds it to `CombatRig.step_slot(1, ...)`.
- **Fixed — Guest HUD showed P1's card:** the sandbox binds the HUD before `GuestSession` sets
  `local_slot = 1`; NetSpike rebinds it to slot 1.
- **Fixed — script errors in every 2P session:** `_log_net` called a non-existent
  `FlightLog.record` (NET lines never reached `COPY FOR AI`) and the Guest telemetry read a
  non-existent `prediction.last_error_m` (an error every frame). Now `FlightLog.note` /
  `last_pos_error`.
- **Fixed — blasts instantiated a fresh `Explosion` per shell** (`OrdnanceFx`): three new particle
  process materials mid-fight (hitch risk on phones; on 4.6.3 headless one particle shader leaked at
  exit after the duel). Blasts now come from the rig's `ExplosionPool`.
- **Tests:** `tests/sim/test_loopback_combat_slice.gd` (80 ms RTT, 20 ms jitter, 5 % drop) —
  pickup, Guest-fired Auto-Cannon over its net input, Homing knockback (< 0.5 m after 300 ms),
  Sky Mortar + Rocket Salvo nodes appear / disappear, mine, Compactor with the Guest as Crusher
  (Special pressed on the Guest) and as victim (bay gap < 0.3 m, eject followed, re-converged),
  KO Takedown mirrored and back to 1.0, HP / ammo / HUD equal, no world event before its
  `sim_tick`. Desktop two-instance LAN run (localhost): Guest Crusher's Auto-Cannon + Compactor
  KO'd the Host prototype with HP / ammo / charges equal on both, no script errors.
- **Owner step:** `docs/playbooks/2p-combat-slice.md` on two phones (each weapon both ways,
  Compactor both roles, slow-mo, ramming, backgrounding) → `COPY FOR AI` on both. If Guest combat
  feels wrong, an ADR (prediction replay, event timing, snapshot rate) comes before T-014.
- **Gap noted:** no auto-respawn after a KO in the 2P sandbox — the Host uses **PAUSE → Reset**
  (match flow arrives with T-017a).

## T-013 `VehicleRegistry`, Golden Crate & Crusher Compactor (done 2026-12-02, ready to tag `v0.2.0`)

- `VehicleRegistry` (id → scene, `veh:` id, tuning prefix, Special id + charges) and `PaintTrim`;
  `CombatRig` gives each car its Slot 2 max charges and Special from the registry.
- **`veh:crusher`**: roster `crusher.glb` on the shared `prototype_visual.gd`, `vehicles.crusher.*`
  (23 m/s, 165 HP, 2 200 kg), hinged jaw plate (`jaws_anim.tres`; rests folded over the container
  so it never blocks the chase view), amber hazard strobes, crush sparks, five mounts + `CompactorBay`.
  Owner feedback (phone): jaw now lies flat on the container (lower hinge), strobes pulse softly
  (weaker, slower), and the rear got hopper / packer lip, step deck + grab rails, striped bumper,
  round lights, corner beacons and mud flaps (`tools/assets/roster/_trucks.py`, 13 090 tris).
- **`spc:compactor`** (`CompactorSpecial` + `CompactorGrab`, all on sim time): capture in the
  `9 m` / `±30°` front cone with LOS (2P: also the target's rewound position, capped `200 ms`);
  whiff = `0.4 s` snap + `1.5 s` cooldown, **charge kept**; grab (`PUPPET`, two-way collision
  exception, `tween_method` onto the live bay in `TWEEN_PROCESS_PHYSICS`, Crusher at `50 %`) →
  crush (`60 dmg` in 4 ticks, only Compactor damage lands, Heavy Impact slow-mo on the first,
  4-wave `compactor_crunch` haptic) → eject (shape query behind-above + 4 fallbacks, zero
  velocities, `reset_physics_interpolation()`, `18 m` throw, `1 s` invulnerable, exception off after
  `0.5 s`). Fail-safes: Crusher KO / flip `> 75°` / round reset / `4 s` timeout; victim KO mid-crush
  is released at the bay first, then the Total Wreck; Crusher falling holds → victim to the
  nearest spawn, no fall damage. `weapons.compactor_simple` = frozen-victim fallback.
- **2P:** snapshot bit 5 (victim) / bit 8 (Crusher) only; the Guest eases a flagged car onto its
  locally shown Crusher's bay (mirrors the collision exception), the own Crusher predicts the
  drive scale, the own victim adopts the newest Host state on release, a remote victim eases from the
  bay over `0.45 s`. Event `compactor_grab` = presentation only.
- **Golden Special Crate** (`GoldenSpecialCrate`, pad kind `special`): first spawn `20 s`, respawn
  `18 s`, Slot 2 to max (stays when full); sandbox pad at `(26, 0, -28)`, `TUNE → REFILL SPECIAL`.
- Sandbox: `TUNE → CAR: PROTOTYPE / CRUSHER` (`SandboxVehicles`) reloads with the player in the
  Crusher. `DamageHull.exclusive_source`; harness / fixture can spawn Crushers.
- Tests: `test_crusher_compactor.gd` (8) + `test_loopback_compactor.gd` (2). Captures
  `.captures/t013-{crusher,crush,sandbox}.png`. Emulator: Crusher driven, `REFILL SPECIAL` →
  `SPECIAL` whiff with the charge kept, 0 script errors.
- Note: the Host moves the victim from the front bay to the eject spot in one frame (spec'd
  teleport + launch); on a Guest it is eased. `waiting for owner:` phone Crusher check (grab
  feel, eject distance, jaw / strobe look) and the `v0.2.0` tag.

## T-012 Debris explosions, damage VFX & `SlowMoDirector` (done 2026-12-02)

- **`SlowMoDirector` autoload** (real time): KO Takedown `0.22x` / `1.6 s` on any `hit_confirmed`
  with `hp_after == 0` (always, overrides, never shortened); Heavy Impact `0.35x` / `0.6 s` on a hit or
  `300 ms` sim burst `>= 40` with an `8 s` cooldown; `request(reason, pos)` for Specials / Compactor /
  barrels later. Eases back over `slowmo.ease_out_ms`; never `0`. Restores `1.0` on pause, scene
  change, match / authority change (disconnect), `round_start`, arena teardown and `_exit_tree`.
  New event `slow_mo_trigger` drives vignette, camera swing to the focus, `ko_rumble` / `ram_thud`;
  a Guest only presents it (snapshot `time_scale_percent` stays the single source).
  `is_takedown_active()` lets the match flow (T-015/T-017) hold `round_over` until the Takedown ends.
- **Damage presentation** (`DamageVfx`, per car, from `hp_changed` + `hit_confirmed` only, so the
  Guest matches): `100 ms` white hit flash, grey hood smoke + sparks at `<= 60 %`, black smoke +
  flames at `<= 30 %`; **Total Wreck** (`Wreck`): blackened chassis, the model's 4 wheels + 3–5
  paint-tinted scrap pieces flying (pooled, `debris` layer vs `world`, gone after `4 s` sim), pooled
  KO explosion (`ExplosionPool`, `x1.7`, new shockwave ring), Host pops + spins the chassis.
- `VfxPrewarm` draws every explosion / smoke / fire / spark / char / vignette material for 4 frames at
  arena load. `AudioDirector`: weapon-hit, explosion crunch, KO bass boom. All numbers in `TUNE`
  (`slowmo.*`, `vfx.*`, `driving.wreck_*`, `camera.slowmo_focus_weight`, `haptics.ko_rumble_strength`).
- Sandbox `TUNE → HIT TARGET −25` (smoke → fire → KO). Test runner cancels slow-mo between tests.
- Tests: `test_slow_mo_and_damage.gd` (14) + `test_loopback_slowmo_damage.gd` (Guest `time_scale` follows
  the snapshot to `0.22` and back to `1.0`, Guest wreck from snapshot HP). Captures
  `.captures/t012-{smoke,fire,wreck-a,wreck-b}.png` (`tests/capture/damage_*.tscn`). Emulator: 4× `HIT
  TARGET` → smoke, fire, KO, 0 script errors.
- `waiting for owner:` phone feel check (KO slow-mo length, smoke/fire readability at distance).

## T-011 Sky Mortar, Homing Missile & Rocket Salvo (done 2026-12-01)

- All 5 Standard Weapons now come from `?` crates (and `TUNE → CYCLE WEAPON`); every number in
  `TUNE → Weapons` (`weapons.sky_mortar_*`, `homing_*`, `rocket_salvo_*`, `projectile_fuse_m`).
- **Sky Mortar:** `MortarMath` lead from horizontal velocity + area-uniform scatter (match RNG);
  shell arcs to `28 m` in `1.9 s`; pulsing ring + disc on `weapon_fired.target_pos`
  `0.55 s` before impact; `30` dmg + upward blast in `2.9 m`. Statistical unit test (2 000 seeded
  shells): non-dodging 20 m/s target ~69 %, Boost + full turn at the ring ~0 %.
- **Homing Missile:** locks at launch in `±45°` / `60 m` with LOS, turns `110°/s`; leaving the cone
  drops the lock for good; sets `MISSILE_LOCKED_WARNING` (HUD `INCOMING!` comes with T-017b).
  **Rocket Salvo:** 3 aim-assisted rockets, `±18°` micro-homing, `12` each.
- Projectiles are swept queries (world ray + proximity fuse) flown by each weapon's
  `step_projectile`; new event `projectile_exploded` (blasts on the Guest's playhead); Guest renders
  projectiles from the interpolated playout. Mines now explode visibly too.
- **Net fix:** weapon impulses went straight to the chassis, so the Host never set
  `EXTERNAL_IMPULSE` (the T-010 mine launch included). The chassis now emits
  `external_impulse_applied` and `HostSession` flags it — loopback Homing knockback re-converges
  in 300 ms (0.05 m).
- Engine quirk (4.6.3): a runtime `GPUParticles3D.process_material` assigned before the node is in
  the tree leaks a particle shader at exit — assign after `add_child` (noted in `vfx/AGENTS.md`).
- Captures `.captures/t011-mortar*.png`; emulator: mortar fired, shell + blast visible, 0 errors.
- `waiting for owner:` phone feel check (mortar dodge window, missile turn rate vs Boost).

## T-010 HP core, weapon slots, `WeaponRegistry`, crates, Auto-Cannon, Mine & mini HUD (done 2026-12-01)

- Started by Antigravity, finished by Claude Code. `DamageHull` (HP from `vehicles.<id>.max_hp`,
  invulnerability on `SimClock`, `ram_detected`, Auto-Cannon `hit_confirmed` aggregated per
  `100 ms`), `AimAssist` cones, `WeaponLoadout` (Slot 1 Standard / Slot 2 Special, pods on
  `HoodMount` / `RoofMount`), `WeaponRegistry` (stable `u8` ids), `wpn:autocannon` (hitscan +
  tracers), `wpn:mine` (`ProjectilePool`, arm / trigger / lifetime / max 3), `PickupManager`
  (`?` Crate, Repair Kit, Boost Pad; Guest bitmask), `CombatRig`, 4 sandbox pads, `CYCLE WEAPON`.
- Mini HUD = the themed `hud_sample.tscn` with live HP bars, weapon card + ammo and Special charges
  (no separate `mini_hud.tscn`; T-017b replaces it).
- **Net fix:** `Authority.deliver_remote` dropped every event with `event_seq` ≤ the newest one, so a
  Guest lost world events (`weapon_fired`, `pickup_collected`) held for the interpolation playhead
  whenever an own-car event (`hit_confirmed`) overtook them. Now dedups by seen seq within a
  256-event window (unit test added).
- **Fixed (from T-007b):** `PlayerInputController` reads touches in `_unhandled_input`, so a touch
  on a visible UI control (buttons, DBG / TUNE / Pause panels, Face-Cam) no longer fires or steers
  (`test_touch_on_ui_button_does_not_fire`, through the real viewport).
- `waiting for owner:` phone combat check (crate → fire Auto-Cannon / drop mines on the target).

## Circular Face-Cam PiP HUD (2026-12-01, owner request, ADR 0020)

- Recorded [ADR 0020](decisions/0020-face-cam-pip-hud.md) and split implementation into two briefs:
  - **[T-026a](tasks/T-026a-face-cam-local-pip.md) (done 2026-12-01, waiting for owner: phone camera check):**
    Android Camera2 front-cam capture + hardware face-detect (`FaceCamController.kt`, `FaceCropMath.kt`,
    zero extra dependencies, `128×128` JPEG @ 15 FPS, lazy `CAMERA` permission), `AndroidBridge`
    bindings, `FaceCamMode` FSM, top-left circular retro-styled `FaceCamPip` widget in HUD (orange P1
    ring, warm retro grade + scanlines, hit flash on `hit_confirmed`, optional tilt horizon leveling,
    swipe left/right `SELF ↔ OFF`, collapsed `CAM` pill when off), `facecam.*` local tuning tab,
    4 GDScript unit tests + 5 Kotlin JUnit tests, sandbox capture verified.
  - **[T-026b](tasks/T-026b-face-cam-2p-stream.md) (done 2026-12-01, waiting for owner: 2-phone cam check):**
    binary codec `0x03` (`NetCodecFaceCam`, `≤ 8 KB` JPEG + `roll_deg` so opponent face stays
    upright too), `FaceCamStream` on droppable ENet channel 2 with adaptive FPS ladder
    (`15 → 8 → 4 → 2`), asymmetric `facecam.share_in_2p` privacy, `SELF → OPPONENT → OFF` swipe
    cycling in 2P LAN, `NO SIGNAL` timeout fallback, unit + loopback tests green.

## Throttle slider & tilt gauge (2026-11-30, owner request, ADR 0018)

- Owner playtest: speed control via swipes was the main problem → bottom-left **throttle slider**
  (analog lever `-1..1`, knob grows + vibrates on grab, gold top cap = double tap for Boost,
  hard launch / hard brake rumble), **stick** instead of steer pads with tilt off, thin **tilt
  gauge** above the bottom-centre HUD. `PlayerInput.throttle` is analog; the chassis decides brake
  vs reverse (half lever → 14.6 m/s of 30, full brake 152 ticks then reverse −10.4 of 10.5 m/s).
- Owner round 2 (alpha.2 test): thinner translucent track, gear pill removed, light notches at
  bottom / centre / top, hard launch / brake rumble from real acceleration (`AccelFeel`).
- Boost bar removed: the throttle knob fills with gold (= Boost meter, one boost: max 40) and
  empties after the double tap. Knob drawn smaller and flat (`throttle_knob_visual_dp` 34 dp) with
  a pulsing halo when ready; the touch area stays `throttle_knob_dp` 60 dp.
- Sides swapped: slider / stick bottom-right, fire on the left half, Special bottom-left.
- HP bars mirrored left / right of the timer (Tekken style).
- Driving controls follow the camera: always opposite the front camera (cutout, else rotation);
  emulator ROTATION_270 → slider left, Special right.
- Screen side choice: Pause `Screen: auto / camera left / camera right` (`controls.screen_orientation`,
  saved); fixed `Reset cars` crash (`controller.throttle` leftover) + test.
- `waiting for owner:` phone feel check (slider size, haptics strength, lever vs spring return —
  all live in `TUNE → controls/haptics`).

## Look round 2 & Prairie Farm groundwork (2026-11-30, T-007c / ADR 0016 item 7, ADR 0017)

- Owner feedback "not professional" → modern remake of 1970s desert car combat: 5 original roster
  cars (`tools/assets/roster/`), desert arena kit, golden-hour palette, strata/hardpan shader,
  weapon crate, retro UI theme (Righteous). Captures `.captures/r2_*.png`, awaiting approval.
- Owner request: shallow slowing water + drive-through barns, **not** on the desert map → new 4th
  arena `arena:prairie_farm` (ADR 0017, brief T-016b). Ready now: `WaterZone` + chassis
  `driving.water_*` (crossing 29 → 14.6 m/s, loopback avg pred. error 0.035 m), `barn.tscn`,
  `water_pool.tscn`, `farm_kit` art, spray VFX, farm look-dev captures.

## T-008b Host/Guest sessions, Guest prediction, authority-follow & interpolation (done 2026-11-30)

- `HostSession` (`PROCESS_MODE_ALWAYS`, 30 Hz snapshots via `Authority.collect_snapshot`, reliable
  `combat_event` forwarding, `apply_external_impulse` + ram `EXTERNAL_IMPULSE` flag, `PositionHistory`
  rewind), `GuestSession` (`PREDICTED` own car + `PUPPET` opponent, `Authority.apply_snapshot`,
  own-car immediate vs world playhead-delayed events, RTT from `last_input_seq` echo).
- `GuestPrediction` (history ring, smooth blend, `RTT/2` ballistic authority-follow, slow-mo blend
  window, hard snap) + `SnapshotInterpolator` (100 ms playout keyed by `sim_tick`, ≤ 150 ms extrap).
- Reusable dual-`SubViewport` `LoopbackHarness` + `test_loopback_driving.gd` (`80 ms` RTT, `20 ms`
  jitter, `5%` drop): 10 s driving avg error **`0.031 m` @ 60 Hz / `0.135 m` @ 30 Hz** (`< 1.5 m`),
  `12 m/s` knockback+launch **`0.126 m` @ 300 ms**, head-on ram **`0.026 m`**, side ram **`0.070 m`**,
  `0.35x` slow-mo max **`0.924 m`** → final **`0.020 m`**.
- Fixed a latent T-008a exit leak exposed by the new `net/` scripts (load order put
  `match_transport.gd` before `loopback_match_transport.gd`): `LoopbackMatchTransport` no longer
  uses its own class at runtime; `create_pair` returns `Array[MatchTransport]` (gotcha in
  `game/net/AGENTS.md`).

## T-008a Transport, loopback, FSM, codecs & Host input queue (done 2026-11-30)

- Wire codecs in `game/core/`: `NetCodec`, `NetCodecInput` (`12 + 4*n` B, max `60 B`),
  `NetCodecSnapshot` (`115 + 19*N` B, max `419 B` ↔ `SnapshotState`), `NetCodecReliable` (`0x10`
  JSON, `full_precision`, `≤ 30 000 B`, `ping`/`pong`/`combat_event` via `SimEventSchema`).
- Pure `game/net/` layer: `MatchTransport` interface, `LoopbackMatchTransport` (deterministic
  latency/jitter/fast-drop on virtual `RealClock`, byte-copy isolation, `WeakRef` pair),
  `ConnectionFsm` (3 s `STALLED`, 8 s `ENDED`, direct `ENDED` on disconnect), `HostInputQueue`
  (1/tick, duplicate ignore, overflow drop `> 4`, starvation repeat → neutral at 12 ticks,
  u8 wrap-safe one-shot counters).
- Added `net.*` local tuning keys + 12 new unit tests (`88 passed, 0 failed`).

## T-007c Look-dev slice & Blender combat cars (done 2026-12-02, look approved by owner)

- Shared look in `game/assets/look/` (`ArenaLook`, `world_environment_base.tres`, `sandbox_palette*.tres`,
  `world_surface.gdshader`, `blob_shadow.tscn`), car juice + layered explosion in `game/sim/vfx/`,
  shared `carwars_theme.tres` + OFL fonts (`Russo One`, `Rubik`), and ADR 0016 boundary checks.
- Blender 5.2.3 asset pipeline (`scripts/build-assets.sh`, `tools/assets/`): generated `rock_mesa`,
  `ramp`, `wall`, textures/flipbooks, and **5 combat-upgraded car GLBs** (`prototype`, `crusher`,
  `interceptor`, `bruiser`, `viper`) in `game/assets/generated/cars/`.
- Captures ready in `.captures/` (`look_boost_upgraded.png`, `cars_showcase.png`, `look_wide.png`,
  `look_explosion.png`, `look_low_sun.png`, `look_ui.png`). Round 2 (`r2_*`) approved by the owner
  2026-12-02 and committed as `docs/screenshots/look-target/{boost,car,cars_showcase,explosion,wide}.png`;
  owner tags `v0.1.0`. Netcode (`T-008a`–`T-009`) proceeds in parallel.

## T-007b Live TUNE panel (done 2026-11-30)

- Autoload `TuningPanel` (`ui:tuning_panel`): schema tabs/rows (slider or toggle, `-`/`+`,
  amber `*`, `↺`), `COPY DIFF JSON` (`car_wars_tuning_patch` envelope), `PASTE JSON`
  (all-or-nothing), `RESET TAB/ALL`, sandbox bar (`REFILL BOOST`, `DUMMY` registered by the
  sandbox). Opens from `DBG` `TUNE`, `F4`, sandbox Pause → `TUNE`. Emulator: edit → copy → paste
  → `COPY FOR AI` (`tuning_diff_keys=1`) checked end to end.
- **Known issue (follow-up):** `PlayerInputController` reads touches in `_input`, so taps on UI
  buttons below the top strip also count as gameplay gestures (seen as `[INP] gesture special`).
  Fixed 2026-12-01 (moved to `_unhandled_input`, see T-010).

## T-007a Prototype car & sandbox (done 2026-11-30)

- Main scene `arena:sandbox`: walls, 2 ramps, pillars, crate pads; player `veh:prototype`
  (Kenney `sedan.glb` on the raycast chassis) with chase cam, tilt/swipe input, `DBG` + `PAUSE`
  buttons, Android back = Pause; target car on `DummyDriver` (`CIRCLE` / `IDLE`).
- Boost owned by the sandbox (`BoostMeter` per slot) → `boost_activated` / `boost_denied` sim
  events (haptics kick, whoosh). Minimal `AudioDirector` (engine pitch by speed).
- Emulator: drove with swipes + tilt (+19° → steer +0.30), Pause/Re-center/Reset work. Found and
  fixed: auto tilt-neutral grabbed the emulator's portrait start (`zero=+90°`, steer pinned) —
  now captured only from a plausible grip held still for `controls.auto_center_settle_ms`.

## T-006b DBG overlay & COPY FOR AI (done 2026-11-30)

- Autoload `DebugOverlay` (`F3` / 3-finger tap with `controls.debug_gestures`): FPS, screen/arena
  IDs, net placeholder, tilt/rotation, throttle, last 12 events, category chips, `TUNE` pill
  placeholder, `COPY FOR AI` (clipboard + `report_<ts>.md/.png`, newest 20 kept).
- `scripts/pull-bug-report.sh [--package] [--serial]` → `.bug-reports/latest/`. Checked end to end
  on the emulator (F3 via `adb shell input keyevent 133`, tap, pull: `.md` + 2400x1080 `.png`).

## T-006a Authority, sim events & flight recorder (done 2026-11-30)

- Autoloads `Authority` (`emit`/`deliver_remote`/`require`, snapshot writer/reader hooks,
  `rewound_position`) and `FlightLog` (owns the 150-entry `FlightRecorder`; sim events, stale
  drops, engine errors via `Logger`, gestures via `attach_input`).
- `SimEventSchema` (5 kinds, typed normalization, envelope JSON round trip), `SnapshotState`.
- `HapticsDirector` reacts to `hit_confirmed` / `*_denied`; `check-boundaries.sh` rule 11 bans
  mutation APIs from `game/ui/` + `game/input/`. Runner now awaits `before_each`/`after_each`.

## T-005 Controls & haptics (done 2026-11-30)

- `GyroProcessor` (gravity roll, low-pass, gyro blend, calibration, curve, invert, both
  alignment flags), `TouchZones` (per-touch ownership, safe area, pads), `GestureRecognizer`
  (dp swipes, real-time windows), `PlayerInputController` (+ keyboard actions), `OrientationLock`,
  `HapticsDirector` autoload (priority guard, `haptics.*` scaling).
- Tilt sign verified in the 4.6.3 source and on the emulator (20° clockwise → roll +20.0°).

## T-004b Chassis & chase camera (done 2026-11-30)

- Split raycast chassis (`Suspension`, `DriveModel`, `RamDetector`, `AutoRighting`) with control
  modes, exact corrections (state replaces the tick's integration), one-shot impulses, PUPPET;
  `ChaseCamera` with unscaled-delta follow/collision, boost FOV, trauma shake.
- 13 sim tests; time-scale 1.0 vs 0.25 within 0.09 m (flat) / 1.8 % (ramp + landing).
- Tests caught: rays starting below ground after hard landings (belly-stuck car), ramp fixture step.

## T-004a Tuning & clocks (done 2026-11-30)

- `TuningConfig` + `TuningSchema` (typed, clamped, step-quantized, bit-exact JSON, sanitized
  overrides, all-or-nothing patches, sim hashes, 2P session), `Tuning` autoload (live
  `tuning_changed`, debounced save, sandbox actions), `SimClock` / virtual `RealClock`,
  `ThrottleStateMachine`, `BoostMeter`, `PlayerInput`, `CarState`; 22 new unit tests.

## T-003 CI & releases (done 2026-11-30)

- `ci.yml` (full verify on ubuntu, debug APK artifact, actionlint) is green; `release.yml` signs
  `car-wars-vX.Y.Z.apk` from `v*` tags (`release-version.sh` codes, highest-published guard, notes).
- Release APK 52 MB (compressed native libs); dry-run release verified on the emulator.

## T-002 Android toolchain (done 2026-12-02, owner confirmed phone + APK install)

- Kenney kits imported (2026-11-30): Car Kit, Racing, City Industrial, Factory, Graveyard +
  Impact / Interface / Sci-fi sounds (`game/assets/kenney_*/`, GLB + `.ogg` only, ~25 MB).
  Cars: Crusher `garbage-truck`, Interceptor `sedan-sports`, Bruiser `truck`, Viper `race-future`.

- `scripts/android-env.sh`: templates, build template, JDK 17 (Temurin), exact SDK/NDK packages,
  editor settings, stable debug keystore → `build/android-env.vars`.
- Kotlin v2 plugin `CarWarsNearby` (haptics, files dir, multicast lock, display rotation, full
  permission manifest, `play-services-nearby 19.3.0`), `AndroidBridge` autoload, two export presets.
- Full `verify.sh` builds the AARs, exports `build/car-wars-debug.apk` and checks the merged manifest;
  the APK was run on the API 37 emulator (rotation readout + vibration confirmed).

## T-001 Bootstrap (done 2026-11-29)

- Engine pinned to **Godot `4.6.3-stable`** (`.godot-version`, `./scripts/install-godot.sh`,
  SHA-512 checked, no Homebrew); `game/project.godot` with Jolt, 60 ticks, physics interpolation,
  `mobile` renderer, the 8 ADR 0002 layers, sensors, strict typing, `sensor_landscape`.
- Test runner scene (load-all scripts/scenes, `unit`/`sim`/`net_real`/`smoke` tiers, tick budgets,
  in-process error counting, `TestLog` markers); self-check proves broken scripts/scenes fail.
- **ADR 0002 engine spike passed** on 4.6.3 + Jolt (`60` ticks/`60` frames at `0.25x`,
  `state.step = 0.25/60`, fall distance within `0.62 %` in sim time).
- `verify.sh` (`--quick` ≈ 3 s, full, `--windowed-smoke`), `check-boundaries.sh`,
  `capture-scene.sh` (rejects missing, `< 20 KB` and single-color captures).

## Spec Review Merge (2026-11-29, pass 1)

Consistency & feasibility pass over all specs (owner-approved defaults; change via new ADR):
- **Controls:** left half = throttle swipes, right half = fire, auto-throttle in `DRIVE`, tilt from
  `Input.get_gravity()`, tilt-off steer pads ([ADR 0011](decisions/0011-touch-zones-and-gravity-tilt.md)).
- **Netcode:** Guest predicts its own car, `100 ms` opponent buffer, counters for one-shots, explicit
  `SimClock`/`RealClock`, **2P spike at `v0.1.1` (T-008/T-009)** with a go/no-go gate
  ([ADR 0012](decisions/0012-netcode-prediction-clocks-and-early-spike.md)).
- **Toolchain:** exact pinned Godot version, Jolt, Android Gradle build, windowed screenshots
  ([ADR 0013](decisions/0013-pinned-toolchain-jolt-gradle-and-windowed-captures.md)).
- **Game design:** round start state, pickup rules, damage/TTK targets, exact Compactor behavior +
  fail-safes + simplified fallback, common arena contract, bot table, match tie/pause rules.
- **Roadmap:** realistic estimate, decision gates, scope cut-line.

## Pre-T-001 Technical Audit (2026-11-29, pass 2)

- **Engine:** time-scale rules (no per-tick impulses, sim time from scaled `delta`, never `0`),
  rays in `_integrate_forces`, fixed collision layers, start-of-tick ram velocities, physics
  interpolation, committed `.uid`/`.import`, T-001 engine spike test ([ADR 0002](decisions/0002-arcade-raycast-rigidbody-physics.md), [ADR 0001](decisions/0001-godot4-text-first-engine.md)).
- **Verification:** scene-based test runner (not `-s`), load-all-scripts, stderr scan, `--fixed-fps`,
  unit/sim tiers, bash 3.2 portability ([ADR 0006](decisions/0006-headless-verify-and-subsystem-boundaries.md)).
- **Context hygiene:** blob rule by array length, append-only shared files, `Public API` sections in
  subsystem `AGENTS.md`, arenas as `layout.json` ([ADR 0008](decisions/0008-context-hygiene-and-plugin-registries.md)).
- **Tuning:** JSON schema (not `.gd`), `sim`/`local` scopes, `sim_schema_hash` +
  `sim_defaults_hash`, Guest session = defaults + Host diff, `sim` read-only in 2P
  ([ADR 0009](decisions/0009-live-tuning-panel-and-json-patch.md)).
- **Android:** v2 plugin via `plugin.cfg` + `EditorExportPlugin` (no `.gdap`), versions aligned with
  the Gradle template, `android-env.sh`, `AndroidBridge`, manifest checks incl.
  `appCategory="game"`, corrected Nearby permission table, multicast lock, emulator NAT note
  ([ADR 0014](decisions/0014-godot-v2-android-plugin-and-gradle-build.md)).
- **Netcode:** per-tick batched inputs (≤ 28 B with `match_id_hash`), Host input queue +
  starvation-neutral fallback, input ownership (Guest throttle, Host boost meter), Nearby
  backpressure + adaptive degradation + bandwidth gate, `32 KB` payload limit, protocol/schema/default
  handshake hashes, stale packet/event rejection, slow-mo from the snapshot only, Compactor/prop/projectile
  rules on Guest ([ADR 0012](decisions/0012-netcode-prediction-clocks-and-early-spike.md)).
- **Authority from day one:** `Authority` + sim event schema in T-006; every feature task emits its
  events and extends the loopback test ([ADR 0015](decisions/0015-authority-and-sim-events-from-day-one.md)).
- **Releases:** semver-derived version codes, `versionName` without `v`, `--prerelease`, 3 secrets,
  full verify in `release.yml`, side-by-side debug package ([ADR 0010](decisions/0010-github-actions-releases-and-obtainium.md)).
- **Bug reports:** stored in the app-specific external dir so they are pullable from release builds
  ([ADR 0007](decisions/0007-ai-flight-recorder-and-screenshots.md)).
- **Tasks:** prototype car + sandbox with target car in T-007, sandbox bar enabled per feature,
  static barrels (Bass Quake detonates them), match/HUD and bot split (T-017/T-018), numbering
  now `T-001`–`T-025` (with `T-004a`/`T-004b`).

## Pre-T-001 Technical Audit (2026-11-29, pass 3)

- **Godot `Engine.time_scale` & `RealClock`:** corrected ADR 0002/0012 & T-001 (`state.step` stays
  `1/60`, physics tick rate drops to `60 * time_scale`); added virtual per-frame `RealClock` for
  `--fixed-fps 60` headless tests; `chase_camera` raycasts in `_process` (unscaled) with physics
  interpolation off; Compactor uses `tween_method` against live `CompactorBay` + velocity zeroing.
- **Android / Nearby / Obtainium:** all Nearby/BT/Location permissions (with `neverForLocation` on
  `BLUETOOTH_SCAN` & `NEARBY_WIFI_DEVICES`, `ACCESS_COARSE_LOCATION` + `ACCESS_FINE_LOCATION`
  `maxSdkVersion="32"`) and `android:appCategory="game"` live exclusively in
  `android-plugin/src/main/AndroidManifest.xml`; Nearby `in_flight` decrements on `CANCELED` and
  resets on connect/disconnect; `version/code` encodes `alpha`/`beta`/`rc` channels cleanly.
- **2P sync:** added `u32 snapshot_seq` + `i16 pitch` (`405 B` max snapshot); Compactor victim
  freeze driven solely by snapshot bit 5 + Guest-Crusher lag tolerance & smooth `eject` blend;
  `prop_destroyed` filtered by `round_index`; Guest restores local `sim` overrides on 2P teardown.
- **Task DAG:** T-008 forwards `Authority.sim_event` ↔ `combat_event`; T-004 split into `T-004a` /
  `T-004b`; `T-006` includes `haptics_director.gd` and replaces bash function-body parsing with
  runtime `assert(Authority.is_authority)` + UI/input grep; sandbox actions use
  `Tuning.register_sandbox_action(...)`; `test_engine_time_scale_resume` moved to T-012.

## Pre-T-001 Technical Audit (2026-11-29, pass 4 — verified against Godot 4.5 source)

Supersedes the conflicting pass-3 notes above (time-scale model, `405 B` / `28 B` packet sizes,
compactor snap rule, `appCategory` in the plugin manifest).

- **`Engine.time_scale` corrected:** the engine keeps `60` physics ticks per real second and scales
  the step (`delta = time_scale / 60`; `main.cpp` `physics_process(physics_step * time_scale)`).
  Removed the input-queue widening and `sim_tick` dedup built on the opposite assumption; Guest
  prediction uses a raised blend around slow-mo ([ADR 0002](decisions/0002-arcade-raycast-rigidbody-physics.md), [ADR 0012](decisions/0012-netcode-prediction-clocks-and-early-spike.md)).
- **Knockback-proof prediction:** authority-follow for Host-applied impulses (`external_impulse`
  flag / velocity error → extrapolated Host state), chassis control modes
  `AUTHORITATIVE / PREDICTED / PUPPET` with state writes only in `_integrate_forces`; tested in
  T-008b with a debug impulse and rams, before any weapon exists.
- **Wire format:** `u16 status_flags` (+ `compactor_active`, `external_impulse`, `frozen`), angular
  velocity (snapshot `115 B`, max `419 B`), input batch `n = clamp(2·ceil(60/hz), 4, 12)` (max
  `60 B`), `sim_tick` in the event envelope (presentation timing), JSON type normalization, RTT from
  the input echo, `match_start.sim_config_hash`, pre-split codec files.
- **Replication without a late rewrite:** `Authority` snapshot writer/reader hooks; every feature
  ships its Guest view + `test_loopback_<feature>.gd`; **T-013b 2P combat slice** right after
  `v0.2.0` ([ADR 0015](decisions/0015-authority-and-sim-events-from-day-one.md)).
- **Physics/design:** barrels are vehicle triggers (never obstacles), guardrails break before
  contact (`barriers` layer 8), Compactor victim attached to the locally shown Crusher, fail-safes
  for victim KO mid-crush and Crusher falling with a victim, KO Takedown never cut by round end.
- **Android/Nearby:** orientation lock via plugin `getDisplayRotation()` (Godot only returns the
  requested orientation), `sensor_screen_aligned = true` from engine source, `appCategory` via the
  export preset, full permission manifest + `play-services-nearby` already in T-002, bandwidth gate
  waits for `HIGH` from `peer_connected`, Bluetooth/Wi-Fi-on checks, host dedupe by
  `host_instance_id`, disconnect = `ENDED`, net nodes `PROCESS_MODE_ALWAYS`, adaptive degradation
  moved to T-024 (after probe data), `two-phone-probe.sh`, `quit_on_go_back = false`.
- **Tooling:** `install-godot.sh` (no Homebrew), template-derived JDK/SDK, exact `sdkmanager`
  components, runner loads every scene/resource, `.gd.txt` fixtures, expected-error markers,
  real-socket test tier, **`capture-scene.sh` from T-001** (agents inspect every scene they write),
  CI `contents: write` / `fetch-depth: 0` / stable debug keystore ([ADR 0006](decisions/0006-headless-verify-and-subsystem-boundaries.md), [ADR 0010](decisions/0010-github-actions-releases-and-obtainium.md), [ADR 0014](decisions/0014-godot-v2-android-plugin-and-gradle-build.md)).
- **Tuning:** step quantization + full-precision JSON, override sanitizing on load,
  `controls.tilt_enabled` / `controls.debug_gestures`, `vehicles.prototype.*`
  ([ADR 0009](decisions/0009-live-tuning-panel-and-json-patch.md)).
- **Task DAG:** HP core moved to T-010, `PlayerInput`/`CarState` to T-004a, mini HUD in T-010,
  waypoint drivability tested in T-015, connection FSM in T-008a; T-006, T-007, T-008, T-017 split;
  nested `AGENTS.md`, task claim rule, owner-only tags ([ADR 0008](decisions/0008-context-hygiene-and-plugin-registries.md)).

- **Visual identity ([ADR 0016](decisions/0016-visual-identity-and-look-dev-gate.md)):** shared
  environment + palettes, `world_surface` shader, required juice budget, UI theme, more CC0
  sources, and **T-007c look-dev slice with an owner-approved look target** before any arena,
  roster car, VFX, HUD or menu task. **Owner decision:** scripted Blender and any tool that
  runs on the owner's Mac Studio may generate assets (`tools/assets/` → `build-assets.sh`, outputs
  committed, CI never needs the tools); a paid asset pack is still not used.

Pass 4 was the last specification review before implementation: **start T-001**.

**Not verified, to confirm in T-009 on real phones:** Nearby `BandwidthInfo` quality semantics,
what outgoing-payload `SUCCESS` means for the in-flight counter, `neverForLocation` discovery.

