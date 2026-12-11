# T-049 — Scrapyard Ring: oil slicks that send cars into a short skid

- **Status:** in progress (Claude Code, 2026-12-11)
- **Read first (context budget):** `game/sim/props/water_zone.gd`, `game/sim/chassis/drive_model.gd`, `game/arenas/scrapyard_ring/layout.json`
- **Touch ONLY:** `game/sim/props/`, `game/sim/chassis/`, `game/arenas/`, `game/config/`, `game/tests/`, docs

## Goal
Owner: "Na arenie złomowisko powinny być plamy oleju, jak się wjedzie w taką plamę to samochód
wpada w krótkotrwały poślizg". Glossy oil slicks on the Scrapyard Ring (ring roads + pit floor,
point-symmetric). A car entering one loses most of its grip for `driving.oil_slip_s` and gets a
yaw kick that grows with speed; static geometry like `WaterZone`, so Host and Guest derive the
same effect, nothing replicated.

## Done when
- Sim test: crossing a slick at speed yaws the car clearly more than the same run without it;
  grip comes back after the slip time.
- `./scripts/verify.sh` green.
