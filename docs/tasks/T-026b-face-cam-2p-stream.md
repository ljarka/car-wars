# T-026b — Circular Face-Cam PiP HUD (Stage 2: 2P Opponent Stream & Adaptive FPS)

- **Status:** done (Antigravity, 2026-12-01); waiting for owner: 2-phone Face-Cam check
- **Read first (context budget):** [ADR 0020](../decisions/0020-face-cam-pip-hud.md), [specs/networking.md](../../specs/networking.md) (§4.2, §5.1), `game/net/AGENTS.md`, `game/core/AGENTS.md`, `game/ui/hud/AGENTS.md`
- **Touch ONLY:** `game/core/net_codec_facecam.gd`, `game/net/face_cam_stream.gd`, `game/net/nearby_match_transport.gd`, `game/net/lan_match_transport.gd`, `game/ui/hud/face_cam_pip.gd` (+ shared files: `net_codec.gd`, `strings.csv`, `game/tests/`)

## Goal
Ship Stage 2 of the Face-Cam PiP (ADR 0020): stream compressed `128×128` face frames between
Host and Guest over LAN and Nearby Connections without impacting gameplay latency, with asymmetric
privacy controls, `SELF → OPPONENT → OFF` swipe cycling, and automatic FPS step-down on slow links.

## Requirements
1. **Wire codec (`game/core/net_codec_facecam.gd`):** binary packet `0x03` (`u8 type`,
   `u32 match_id_hash`, `u16 frame_seq`, `u16 jpeg_len`, JPEG payload; hard cap `≤ 8 192 B`). Drop
   mismatched `match_id_hash` or stale `frame_seq`.
2. **Low-priority transport & adaptive FPS (`game/net/face_cam_stream.gd`):**
   - Send only when `facecam.share_in_2p` is enabled and local camera is active; never block or
     queue behind gameplay. On Nearby, send only when `in_flight == 0`; on LAN, send unreliable.
   - Step down send FPS (`15 → 8 → 4 → 2 FPS`) when RTT or backpressure drops exceed thresholds,
     and step back up after a stable recovery window.
3. **Asymmetric privacy & 2P HUD:** expose `Share my camera in 2P` toggle in 2P Lobby / Pause.
   Swipe left/right on the circle cycles `SELF → OPPONENT → OFF`. When `OPPONENT` is selected and
   the peer has sharing off or no frames arrive within timeout, show a stylized static/no-signal
   avatar with P2 ring color; hit flash reacts to `hit_confirmed` for whichever player is shown.
4. **Tests:** unit tests for `NetCodecFaceCam` (round-trip, size cap, stale drop) and the adaptive
   FPS ladder; `tests/sim/test_loopback_facecam.gd` verifying opponent frames render on both Host
   and Guest, asymmetric privacy works, and gameplay snapshot/input delivery is unaffected under
   simulated latency/drop.

## Done when
- `./scripts/verify.sh` green incl. `test_loopback_facecam.gd` and unit tests; 2-phone Nearby/LAN
  playtest check noted (`waiting for owner`).
