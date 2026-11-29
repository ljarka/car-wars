# Mission

> Part of the project constitution: **mission** (why) · [tech stack](tech-stack.md) (how) ·
> [roadmap](roadmap.md) (what and when). Read all three before starting a feature; change them
> together when one changes.

## Purpose

**Car Wars** is a fast, punchy 3D vehicular combat game for Android — combining the characterful
armed cars, roof-mounted weapons, and interactive arenas of *Vigilante 8* with the instant pick-up
fun and `?` crates of *Mario Kart Battle Mode*. Two players in the same room connect their phones
wirelessly in one tap and duel in Best-of-3 rounds with zero servers, zero accounts, and zero
internet required.

## Target audience

| Who | Role | What they need from us |
|---|---|---|
| **Two friends / family in the same room** (primary) | Pull out two Android phones, connect in 1 tap, and play 3-minute vehicular combat duels anywhere (living room, train, outdoors) | Zero-router wireless pairing, all cars & arenas unlocked from minute one, intuitive gyro + swipe controls, thrilling 60 FPS 3D action |
| **Solo player** (secondary) | Plays quick matches or practices vehicles/arenas | Fun Solo vs. AI Bot mode (`Easy / Normal / Hard`), local nickname, and match win stats |
| **AI coding agents** (builders) | Build, test, and maintain the game (Antigravity, Claude Code) | 100% plain-text Godot 4 files (`.gd`, `.tscn`, `.tres`, `.csv`) + tiny Kotlin Android plugin, strict static typing, headless CLI tests, and one `./scripts/verify.sh` gate |

## The problem

1. Couch/room vehicular combat classics (*Vigilante 8*, *Twisted Metal*, *Mario Kart Battle*) are
   almost absent on mobile without online-only matchmaking, pay-to-win progression, and screen-hogging
   virtual dual thumbsticks.
2. Heavy binary 3D engines (Unity, Unreal) lock scenes and prefabs behind GUI editors and opaque
   GUID YAML files that slow down AI agents and break automated CLI verification.

## Value proposition

- **True room-scale wireless 2P:** Google Nearby Connections (`P2P_POINT_TO_POINT`) connects two
  Android phones directly over BLE + Wi-Fi Direct without needing a Wi-Fi router or mobile hotspot
  — plus ENet/UDP LAN mode for desktop instances, desktop ↔ emulator (join by IP), and phones on a
  shared Wi-Fi.
- **Clutter-free tactile controls:** Landscape gyro steering + swipe up/down throttle & brake +
  double swipe up boost + right-side tap for Standard Weapon + golden button for Vehicle **Special**.
- **All-in arcade roster from the start:** All 4 Vigilante-style armed vehicles and all 3
  interactive 3D arenas (explosive barrels, ramps, breakable guardrails) are unlocked out of the box.
- **Agent-native 3D engine:** Godot 4 with strict statically typed GDScript, plain-text `.tscn`
  scenes, public-domain CC0 `.glb` & `.ogg` assets (Kenney), and headless CLI test execution.

## Guiding principles

1. **Playable vertical slice early.** Get one armed car driving, boosting, shooting, and blowing up
   barrels in 3D before scaling out all vehicles, arenas, and wireless polish.
2. **100% text-driven & CLI-verifiable.** Every scene (`.tscn`), resource (`.tres`), script (`.gd`),
   translation (`.csv`), and plugin file (`.kt`) is human-readable text editable by AI agents without
   opening the Godot GUI (ADR 0001).
3. **Strict static typing & headless tests.** GDScript runs with `untyped_declaration = error`;
   `godot --headless` parses all scripts and runs automated physics, combat, input, and 2P loopback
   tests on every change (ADR 0002, ADR 0006).
4. **Offline-first, dual-transport multiplayer.** Game code talks only to `MatchTransport`: Nearby
   Connections on Android hardware, ENet/UDP on LAN/Mac/emulators, and deterministic loopback in
   unit tests (ADR 0004). Every gameplay mutation goes through one `Authority` model from the first
   gameplay task, so Solo is simply "Host without a Guest" (ADR 0015).
5. **Tactile hardware controls + desktop/emulator parity.** Gyro + gestures feel natural on phones,
   while keyboard/virtual controls let agents and developers play and test on Mac & Android emulators
   (ADR 0005, ADR 0011).
6. **De-risk the riskiest thing first.** Two-phone driving sync over Nearby is proven in a spike
   (`v0.1.1`) before combat content is built; scope is cut by the roadmap's cut-line, never by
   dropping 2P (ADR 0012).
7. **Zero asset bottlenecks.** Use cohesive CC0 `.glb` 3D kits and CC0 `.ogg` audio (Kenney) paired
   with Godot `GPUParticles3D` and shaders — zero Blender dependency required for MVP (ADR 0003).

## Non-goals (for MVP)

- **No internet multiplayer, cloud backend, or user accounts.**
- **No iOS or web release.** Android is the target player platform (macOS desktop runs natively via
  Godot for fast agent/dev iteration and LAN testing).
- **No grind or locked content.** All 4 cars and 3 arenas are unlocked immediately; local storage
  only keeps nickname, settings, and match win/loss stats.
- **No monetization, ads, or in-app purchases.**
- **No 3–4+ player lobbies in MVP.** Focused on tight 1v1 Best-of-3 duels first.

## What success looks like (MVP)

1. **Two phones, one room, < 15 seconds to battle:** Two Android phones connect in 1 tap (no PIN,
   no Wi-Fi router), pick vehicles & arena in the shared Lobby, and play a smooth 60 FPS Best-of-3
   duel in which the Guest's own steering feels as immediate as the Host's.
2. **Complete Vigilante-style combat loop:** 4 armed vehicles with visible roof/hood weapon mounts
   and unique **Specials**, 5 standard weapons from `?` crates + contested Golden Special Crates,
   and 3 interactive 3D arenas with explosive barrels, ramps, and breakable rooftop guardrails.
3. **Full Solo & Bilingual Polish:** Solo vs. AI Bot (`Easy / Normal / Hard`), EN + PL UI, dynamic
   engine audio + SFX + haptics, edge enemy indicator + incoming missile alarm.
4. **Green CLI verification:** `./scripts/verify.sh` validates boundaries, GDScript static types,
   headless simulation & 2P loopback tests, the Kotlin Nearby plugin, and headless Android APK export.
