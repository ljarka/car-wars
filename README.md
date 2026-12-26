# Car Wars

[![CI](https://github.com/ljarka/car-wars/actions/workflows/ci.yml/badge.svg)](https://github.com/ljarka/car-wars/actions/workflows/ci.yml)
[![Latest release](https://img.shields.io/github/v/release/ljarka/car-wars)](https://github.com/ljarka/car-wars/releases/latest)

Android 3D vehicular combat game inspired by **Vigilante 8**, **Mario Kart Battle Mode**, and
**Burnout** slow-motion takedowns — built with **Godot 4** and **Google Nearby Connections**.

Drive armed vehicles across interactive 3D arenas, launch self-guiding **Sky Mortars** and rocket
salvos, crush rivals inside the **Crusher** garbage truck's hydraulic compactor in **Burnout-style
slow motion**, and duel a friend wirelessly in the same room with 1 tap — no server, no internet,
no router required.

> **Status:** `v1.8.0` — full Solo loop (Title, 3D Garage, 6 Arenas, AI Bot Easy/Normal/Hard, Best-of-3 Battle HUD & Results), Sandbox on any arena with any car, downloadable Vehicle Library cars, 1-tap Nearby + LAN 2P wireless play, 2P Face-Cam PiP, and live `TUNE` / `DBG` tooling.

## Screenshots

*(Captured deterministically from the game's real 3D scenes & UI via `./scripts/capture-screenshots.sh`.)*

| Title Screen (EN + PL) | 3D Vehicle Garage (Crusher) | Desert Canyon · Sky Mortar |
|---|---|---|
| <img src="docs/screenshots/01-title-menu.png" alt="Title Screen" width="400"/> | <img src="docs/screenshots/02-garage-crusher.png" alt="3D Garage Crusher" width="400"/> | <img src="docs/screenshots/03-desert-sky-mortar.png" alt="Desert Canyon Sky Mortar" width="400"/> |

| Rooftop Helipad · Compactor Slow-Mo | Scrapyard Ring · Bass Quake | Live `TUNE` & AI Debug (`COPY FOR AI`) |
|---|---|---|
| <img src="docs/screenshots/04-rooftop-compactor-slowmo.png" alt="Rooftop Compactor Slow-Mo" width="400"/> | <img src="docs/screenshots/05-scrapyard-bass-quake.png" alt="Scrapyard Bass Quake" width="400"/> | <img src="docs/screenshots/06-tuning-and-debug.png" alt="Live TUNE and DBG" width="400"/> |

### Arenas

*(In-game Arena Select previews, rendered by `tests/capture/capture_arena_thumbs.tscn`: painted horizon panoramas in the sky and AO baked into the buildings.)*

| Desert Canyon | Scrapyard Ring | Rooftop Helipad |
|---|---|---|
| <img src="game/assets/generated/textures/arena_desert_canyon.png" alt="Desert Canyon" width="300"/> | <img src="game/assets/generated/textures/arena_scrapyard_ring.png" alt="Scrapyard Ring" width="300"/> | <img src="game/assets/generated/textures/arena_rooftop_helipad.png" alt="Rooftop Helipad" width="300"/> |

| Prairie Farm | Warsaw Bemowo | Sandbox Test Field |
|---|---|---|
| <img src="game/assets/generated/textures/arena_prairie_farm.png" alt="Prairie Farm" width="300"/> | <img src="game/assets/generated/textures/arena_warsaw_bemowo.png" alt="Warsaw Bemowo" width="300"/> | <img src="game/assets/generated/textures/arena_sandbox.png" alt="Sandbox Test Field" width="300"/> |

| Frost Pass | Paradise Island |
|---|---|
| <img src="game/assets/generated/textures/arena_frost_pass.png" alt="Frost Pass" width="300"/> | <img src="game/assets/generated/textures/arena_paradise_island.png" alt="Paradise Island" width="300"/> |

## Install & Update (Obtainium)

Signed APKs are built by GitHub Actions for every release and published to
[GitHub Releases](https://github.com/ljarka/car-wars/releases):

1. Open **[Obtainium](https://github.com/ImranR98/Obtainium)** on each Android phone → **Add App**.
2. Paste `https://github.com/ljarka/car-wars` (enable *Include prereleases* for early `v0.x` test builds) → **Add** → **Install**.
3. Future releases update in-place in one tap, keeping your nickname, match stats, and custom `TUNE` overrides.

Full CI/signing details: [docs/release-and-obtainium.md](docs/release-and-obtainium.md).

## Highlights

- **1-Tap Local Wireless 2P Duels:** Two Android phones in the same room pair over Google Nearby
  Connections (`P2P_POINT_TO_POINT` via Bluetooth/BLE with Wi-Fi Direct upgrade) with zero router/hotspot, plus LAN/UDP
  mode for desktop, emulator (join by IP) & shared Wi-Fi, and **Solo vs. AI Bot** (`Easy / Normal / Hard`, or a five-fight tournament with a boss).
- **Six Arenas & Sandbox:** Desert Canyon, Scrapyard Ring, Rooftop Helipad, Prairie Farm (drive-through
  barns, ponds) and Warsaw Bemowo (panel blocks, drive-in underground car park, roll-up doors,
  conveyor belts, a car lift to a tower roof). The Sandbox drives any car on any arena.
- **Mobile-Friendly Good Looks:** ambient occlusion and weathering baked into the buildings in
  Blender, a painted horizon panorama per arena in the sky shader (no extra geometry), batched
  foliage, and a `DBG` line with draw calls, GPU / CPU render time and VRAM for phone checks.
- **Spectacular Destruction & *Burnout* Slow-Mo:** Multi-stage fireball explosions, flying wheels &
  scrap debris, progressive smoke/fire damage, and synchronized **`0.22x`–`0.35x` slow-motion impact
  & takedown cameras** on devastating hits and KOs.
- **Iconic *Vigilante 8* Roster & Specials (all unlocked from start):**
  - **Crusher (Garbage Truck):** *Hydraulic Compactor* — sucks enemy cars inside its rear bay,
    crushes them in slow-mo with sparks & grinding metal, and blasts them out!
  - **Interceptor (Muscle Coupe):** *Twin Plasma Overdrive* — high-energy electromagnetic barrage.
  - **Bruiser (Monster Pickup):** *Bass Quake* — seismic shockwave launching cars skyward and detonating nearby barrels.
  - **Viper (Combat Buggy):** *Swarm Storm* — 6 vertical-launch homing micro-missiles raining from above.
- **Guided Artillery & Rocket Arsenal (`?` Crates):** **Sky Mortar** (shoots straight up into the sky
  and drops onto the opponent's predicted position — dodge it when the ground ring appears!), **Homing Missiles**, **3x Rocket Salvo**,
  **Auto-Cannon**, and **Proximity Mines**.
- **Tactile Landscape Controls & Dual Weapon Slots:**
  - **Tilt left / right** — steer, with a thin tilt gauge on the HUD (or an on-screen stick with tilt off)
  - **Throttle slider bottom corner opposite the front camera** — knob up = drive (top = full speed), centre = hold, down = brake, then reverse
  - **Golden Boost button above Special** — Boost / Turbo (fills with gold and pulses when ready; identical for tilt and stick)
  - **Tap / hold the camera-side half** — fire Standard Weapon (Slot 1, with gyro-friendly aim-assist)
  - **Golden Special button (camera-side bottom corner)** — fire Vehicle Special (Slot 2)
- **Multi-Layered Android HD Haptics (`VibrationEffect` Waveforms):** Knob grab clicks, hard launch / brake rumble,
  2-stage Boost turbine kick, staccato gunfire recoil, `"INCOMING!"` radar heartbeat, **4-wave
  hydraulic crunch** inside *Crusher's* Compactor, and decaying *Burnout* Slow-Mo explosion rumbles
  (live-tunable under `Haptics` in `TUNE`).
- **Live Game-Feel `TUNE` Panel & `COPY FOR AI` Telemetry:**
  - Adjust gyro, suspension, drift, camera, slow-mo, and weapon sliders **live on the phone** and tap
    **`COPY DIFF JSON`** to send exact parameter tweaks to an AI agent ([docs/tuning-panel.md](docs/tuning-panel.md)).
  - Tap **`COPY FOR AI`** in the `DBG` overlay to copy a 150-event diagnostic trace ([docs/debug-protocol.md](docs/debug-protocol.md)).

## Documentation

- **Constitution:** [specs/mission.md](specs/mission.md) · [specs/tech-stack.md](specs/tech-stack.md) · [specs/roadmap.md](specs/roadmap.md)
- **Game Design Specification:** [specs/game-design.md](specs/game-design.md)
- **Multiplayer Protocol:** [specs/networking.md](specs/networking.md)
- **Live Game-Feel Tuning Panel:** [docs/tuning-panel.md](docs/tuning-panel.md)
- **AI Debug & Bug-Report Protocol:** [docs/debug-protocol.md](docs/debug-protocol.md)
- **Releases & Obtainium:** [docs/release-and-obtainium.md](docs/release-and-obtainium.md)
- **Architecture Decisions (ADRs):** [docs/decisions/README.md](docs/decisions/README.md) (`0001`–`0023`)
- **MVP Task Queue & Status:** [docs/tasks/README.md](docs/tasks/README.md) (`T-001`–`T-038`) · [docs/STATUS.md](docs/STATUS.md) · [docs/CHANGELOG.md](docs/CHANGELOG.md)
- **AI Agent Guide:** [AGENTS.md](AGENTS.md)
