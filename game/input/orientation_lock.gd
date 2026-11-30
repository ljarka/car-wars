## Per-round orientation lock (ADR 0011 item 3): at the countdown the screen is locked to the
## landscape side the phone is held in, menus go back to `sensor_landscape`. The side comes from
## `AndroidBridge.display_rotation()` (Godot's `screen_get_orientation()` only returns the
## requested mode). Desktop/unknown rotation -> `SCREEN_LANDSCAPE`.
## Public (static): `orientation_for_rotation(rotation) -> int`, `lock_current_landscape() -> int`,
## `unlock()`.
class_name OrientationLock
extends RefCounted


## Android `Surface.ROTATION_270` = reverse landscape; everything else maps to landscape.
static func orientation_for_rotation(rotation: int) -> DisplayServer.ScreenOrientation:
	if rotation == 3:
		return DisplayServer.SCREEN_REVERSE_LANDSCAPE
	return DisplayServer.SCREEN_LANDSCAPE


static func lock_current_landscape() -> DisplayServer.ScreenOrientation:
	var orientation: DisplayServer.ScreenOrientation = orientation_for_rotation(
			AndroidBridge.display_rotation())
	DisplayServer.screen_set_orientation(orientation)
	return orientation


static func unlock() -> void:
	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
