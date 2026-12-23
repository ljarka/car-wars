## Landscape side of an iPhone as Android `Surface.ROTATION_*`: 1 = camera left, 3 = camera right.
## Godot 4.8 iOS reads the interface orientation from `delegate.window`, which is nil under its
## SwiftUI lifecycle, so `Input` sensors stay in the portrait device frame (ADR 0025). A fixed
## orientation gives the side directly; otherwise gravity's device x does (held when near flat).
## Public (static): `current() -> int`, `resolve(gravity, orientation, last) -> int`.
class_name IosRotation
extends RefCounted

## Device-x gravity (m/s^2) needed to pick a side.
const SIDE_THRESHOLD: float = 4.0

static var _last: int = 1


static func current() -> int:
	_last = resolve(Input.get_gravity(), DisplayServer.screen_get_orientation(), _last)
	return _last


static func resolve(gravity: Vector3, orientation: int, last: int) -> int:
	if orientation == DisplayServer.SCREEN_LANDSCAPE:
		return 3
	if orientation == DisplayServer.SCREEN_REVERSE_LANDSCAPE:
		return 1
	if absf(gravity.x) < SIDE_THRESHOLD:
		return last
	return 3 if gravity.x > 0.0 else 1
