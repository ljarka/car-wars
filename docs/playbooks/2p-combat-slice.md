# 2P Combat Slice Checklist (T-013b, `v0.2.1` gate)

Two phones on the same Wi-Fi (or one phone's hotspot), or a desktop Host + phone Guest. Automated
counterpart: `game/tests/sim/test_loopback_combat_slice.gd` (80 ms RTT, 20 ms jitter, 5 % drop).

## Connect
1. On both devices: **PAUSE → 2P Wi-Fi (LAN)**.
2. Each player taps **YOUR CAR ▸** until it shows the car to drive (Nova = prototype, Crusher, …).
   The pick is locked once connected; mirror matches are allowed.
3. Phone A: **HOST (P1)**. Phone B: **FIND HOST** → tap Phone A (or type its IP → **JOIN**).
4. Both enter the sandbox showing *both* picked cars; each HUD shows its **own** HP and weapon card
   (P2's card on the Guest).

## Weapons — run each one in both directions (Host shoots Guest, then Guest shoots Host)
Pick up `?` crates (or `TUNE → CYCLE WEAPON` on the Host) to get each weapon.
- [ ] **Built-in MG:** tracers on both screens; HP bars agree on both phones.
- [ ] **Auto-Cannon:** burst damages the target; ammo count on the card matches on both phones.
- [ ] **Proximity Mine:** mine shows at the same spot on both screens, detonates once.
- [ ] **Sky Mortar:** warning ring on the target on both screens; the blast on the Guest is never
      before the shell lands.
- [ ] **Homing Missile:** a hit knocks the car back; the Guest's own car settles within ~0.3 s with
      no rubber-band snap.
- [ ] **Rocket Salvo:** three rockets, small blasts, HP agrees.
- [ ] **Pads:** a taken pad disappears on both screens and returns together.
- [ ] **Golden Crate:** refills the Special charge for whoever drives over it.

## Compactor (needs a Crusher) — both roles
- [ ] **Guest is the victim** (Host drives Crusher): the Guest car sits in the Host Crusher's jaws
      for the whole crush, takes the ticks, then is thrown out and lands without teleporting.
- [ ] **Guest is the Crusher** (Guest drives Crusher): the Guest's Special press grabs the Host car,
      the Guest Crusher slows down while crushing, the victim stays in its jaws, then is ejected.
- [ ] Whiff (nobody in front): the charge is kept on both phones.

## Slow-mo & ramming
- [ ] **KO Takedown:** a KO slows both phones together and both return to normal speed. Host:
      **PAUSE → Reset** restores both cars after a KO.
- [ ] **Heavy Impact** (≥ 40 damage in one burst, e.g. Compactor) slows both phones together.
- [ ] **Ramming:** head-on and side rams at speed; both cars converge smoothly, ram damage agrees.

## Backgrounding
- [ ] Background the Guest for 5 s and return: Host shows `STALLED`, play resumes (or ends after
      8 s) and slow-mo is never left stuck.

## Report
On both devices tap **DBG → COPY FOR AI** and paste both reports to the AI with a note on what felt
wrong. If Guest combat feels wrong (late hits, rubber-banding, late blasts), an ADR (prediction
replay, event timing, snapshot rate) comes **before** T-014.
