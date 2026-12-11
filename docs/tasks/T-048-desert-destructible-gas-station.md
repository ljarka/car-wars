# T-048 — Desert Canyon: detailed gas stations inside the walls, blown up in 5 damage stages

- **Status:** in progress (Claude Code, 2026-12-11)
- **Read first (context budget):** `game/sim/props/destructible_prop.gd`, `game/sim/damage_vfx.gd`, `tools/assets/arena_kit/_buildings.py`
- **Touch ONLY:** `tools/assets/arena_kit/`, `game/assets/generated/arena_kit/`, `game/sim/props/`, `game/sim/weapons/combat_rig.gd`, `game/sim/audio_catalog.gd`, `game/arenas/`, `game/config/`, `game/tests/`, docs

## Goal
Owner: "Ta stacja benzynowa powinna być wewnątrz ogrodzenia, powinna mieć więcej detali i powinna
dać się wysadzić, uszkodzenia podobnie jak samochód 5 stopni i na końcu wielki wybuch".
The two stations stood outside the arena walls (x = +-97) as scenery. Move them inside the
point-symmetric corners (+-53, +-72), solid, with much more detail (window frames, vending
machine, ice chest, air pump, AC unit, bollards, price board, oil stains, clutter), and make each
a prop kind `gas_station`: weapon / ram / blast damage walks it through the car's five stages
(clean, light: glass broken + lights out, smoking, burning, wrecked) and at 0 HP a big
multi-burst explosion damages and throws nearby cars, chains into its pumps and leaves a burnt
ruin until the round resets. Pumps become real `gas_pump` props under the canopy.

## Done when
- Sim test: damage walks the stages; 0 HP blows it, hurts a nearby car, chains the pumps,
  swaps to the ruin; reset restores it; a Guest follows the stage from events + mask.
- Captures of every stage. `./scripts/verify.sh` green.
