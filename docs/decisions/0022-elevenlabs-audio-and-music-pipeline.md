# 0022 — ElevenLabs API for Sound Effects & Background Music

- Status: Accepted (owner request, 2026-12-03; amends ADR 0003 for audio)
- Date: 2026-12-03

## Context

Kenney CC0 audio packs are clean placeholders, but *Car Wars* needs distinct, punchy 1970s vehicular
combat audio (*Vigilante 8* × *Burnout* vibe): a unique engine signature per vehicle, realistic
sheet-metal collisions, suspension landing thuds, water splashes, distinctive weapons and Specials,
and an atmospheric 1970s desert funk-rock arena soundtrack. The owner has an ElevenLabs Starter
subscription (commercial license + API access).

## Decision

1. **ElevenLabs Sound Generation API is our pipeline for SFX and background music**
   (`POST https://api.elevenlabs.io/v1/sound-generation`), driven by the committed script
   `tools/assets/sfx/generate_elevenlabs.py`.
2. **Local key only, outputs committed:** the API key lives outside git in
   `~/.config/carwars/elevenlabs.env` (or `ELEVENLABS_API_KEY`). Generated MP3s are trimmed for
   zero-latency attack (`silenceremove`), loudness-normalized (`loudnorm`), seamlessly crossfaded
   for loops (`engine_*`, `music_arena`), and committed to `game/assets/generated/sfx/` alongside
   their `.import` files. CI and the game never call the API.
3. **Iterating on playtest feedback:** when the owner reports that a sound or music track feels off
   during playtests, agents refine its prompt / duration / `prompt_influence` in
   `tools/assets/sfx/generate_elevenlabs.py` and regenerate only that asset with
   `python3 tools/assets/sfx/generate_elevenlabs.py --only <name> --force`, keeping the game's
   1970s retro vehicular combat aesthetic (gritty analog engines, punchy arcade combat, desert
   funk-rock soundtrack — never sterile sci-fi stock sounds).
4. **Catalog & wiring:** `game/sim/audio_catalog.gd` (`AudioCatalog`) maps vehicles, weapons,
   Specials, impacts, suspension, water splash, guardrails, pickups, explosions, KO boom, and music
   to `AudioDirector`; volumes live in `audio.*` (`local` scope in `TUNE → Audio`).

## Consequences

- `game/assets/LICENSE-ASSETS.md` records `generated/sfx/` under `CC0 1.0 / ElevenLabs Commercial`.
- Any future sound additions (e.g. announcer callouts or new arena music in T-025) go through
  `tools/assets/sfx/generate_elevenlabs.py` so every asset is reproducible and easy to re-roll.

## How to verify it still holds

- `./scripts/verify.sh` loads every `.mp3` and `AudioCatalog` / `AudioDirector` with 0 errors and
  verifies `LICENSE-ASSETS.md` and committed `.import` files.
