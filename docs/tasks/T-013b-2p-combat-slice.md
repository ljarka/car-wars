# T-013b — 2P Combat Vertical Slice (Weapons, Compactor & Slow-Mo over LAN)

- **Status:** done (2026-12-02; waiting for owner: two-phone checklist) — **second 2P gate, `v0.2.1`**
- **Read first (context budget):** [specs/networking.md](../../specs/networking.md) (§3.2, §3.5), [ADR 0012](../decisions/0012-netcode-prediction-clocks-and-early-spike.md), `game/net/AGENTS.md`, `game/sim/AGENTS.md`, `game/sim/specials/AGENTS.md`, `game/ui/AGENTS.md`
- **Touch ONLY:** `game/net/` (fixes only), `game/ui/net_spike.tscn` (+ `.gd`: car picker, "combat sandbox" mode), `game/tests/sim/test_loopback_combat_slice.gd`, `docs/playbooks/2p-combat-slice.md`, small Guest-view fixes in the feature files named by failing tests (list them in the commit)

## Goal
Every feature since T-010 already ships its events, snapshot writer and Guest reader. This task
plays them **together** on two devices right after the first combat content exists — before the
roster, arenas, bot and menus are built on top — so combat-sync problems cost one task, not ten.

## Requirements
1. `net_spike` "combat sandbox": both players in the sandbox with the HUD (`ui/hud/hud_sample`; no
   separate `mini_hud`), each picks
   prototype or Crusher; pickups, all 5 Standard Weapons, Golden Crate, Compactor and slow-mo
   active. Works over LAN (and Nearby when T-009 is accepted).
2. `test_loopback_combat_slice.gd` (`80 ms` RTT, `20 ms` jitter, `5%` drop): scripted duel —
   pickup → Auto-Cannon burst → Homing hit with knockback on the Guest car → Sky Mortar → mine →
   Compactor grab with the Guest as victim **and** as Crusher → KO with Takedown slow-mo. Asserts
   on the Guest: HP and ammo equal the Host's, projectile nodes appear and disappear, pads hide,
   victim stays attached to the shown Crusher (max gap `< 0.3 m`), authority-follow re-converges
   `< 300 ms` after each knockback and after eject, `Engine.time_scale` mirrors and returns to
   `1.0`, events are presented no earlier than their `sim_tick` on the playhead.
3. Fix what the test and a desktop two-instance session reveal; keep fixes inside the owning
   feature file (its Guest reader) or `game/net/`.
4. `docs/playbooks/2p-combat-slice.md`: owner checklist (each weapon both ways, Compactor both
   roles, slow-mo, ramming, backgrounding) ending with `COPY FOR AI` on both devices.

## Done when
- `./scripts/verify.sh` green; two desktop instances fight in the sandbox. **Owner step:**
  two-device checklist; if Guest combat feels wrong, write an ADR (prediction replay, event
  timing, snapshot rate) **before** T-014. Report **ready to tag `v0.2.1`**
  (`waiting for owner` allowed; continue with T-014 meanwhile).
