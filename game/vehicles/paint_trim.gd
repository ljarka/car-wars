## P1 / P2 paint trims (content, like a texture, T-013): the body `paint` colour of slot 0 (rust
## orange) and slot 1 (petrol blue), co-op bots (slots 2+, T-059) dark violet, shared by every roster car, wreck scrap and HUD accents.
## Public: `PAINTS`, `color(slot) -> Color`.
class_name PaintTrim
extends RefCounted

const PAINTS: Array[Color] = [Color(0.62, 0.13, 0.03), Color(0.05, 0.28, 0.42), Color(0.2, 0.05, 0.3)]


static func color(slot: int) -> Color:
	return PAINTS[clampi(slot, 0, PAINTS.size() - 1)]
