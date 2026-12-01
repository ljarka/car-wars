# 2P Driving Spike Checklist (T-008c / T-009)

Run on two phones on the same Wi-Fi (or one phone's hotspot), or desktop Host + phone Guest.

## Connect
1. Open the app on both devices → tap **PAUSE → 2P LAN**.
2. On Phone A (Host): note the displayed local IP (e.g. `192.168.x.x`) and tap **HOST (P1)**.
3. On Phone B (Guest): enter Phone A's IP and tap **JOIN (P2)**.
4. Both devices enter the sandbox within ~1–2 s; Phone A controls the red P1 car, Phone B controls
   the blue P2 car.

## Driving & Sync Checks
1. **Free drive (30 s):** both players steer, accelerate, brake, reverse, and hit ramps. Verify the
   Guest's own steering feels instant (~0 ms) and the opponent moves smoothly without jitter.
2. **Head-on & side ram:** collide head-on and from the side at medium/high speed. Verify both cars
   converge smoothly without teleporting.
3. **`IMPULSE` button (Host):** tap `IMPULSE` on Host to knock the Guest car up & back. Verify the
   Guest car converges cleanly within ~300 ms.
4. **`SLOW-MO` button (Host):** tap `SLOW-MO` on Host (`0.35x` for `0.6 s`). Verify both phones
   enter and exit slow-mo together without snapping.
5. **Stall recovery:** background the Guest app for 5 s, then return. Verify Host shows `STALLED`
   at 3 s and resumes cleanly on return (or ends cleanly after 8 s).
6. **Telemetry:** tap `DBG → COPY FOR AI` on both phones and record RTT / correction findings in
   `docs/STATUS.md`.
