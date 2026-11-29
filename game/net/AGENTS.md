# game/net

## Scope
`MatchTransport` (`Nearby`, `LAN`, `Loopback`), connection FSM, host/guest sessions,
prediction, authority-follow, interpolation, lobby (ADR 0004, ADR 0012). Multiplayer code talks
only to `MatchTransport`; net nodes use `PROCESS_MODE_ALWAYS`.

## Files
- _(empty — created by T-008a on)_

## Public API
- _(none yet)_

## Tests
- `tests/sim/` (loopback), `tests/net_real/` (real sockets, wall clock).
