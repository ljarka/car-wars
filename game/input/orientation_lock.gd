## Landscape orientation (ADR 0011 item 3, ADR 0018): `controls.screen_orientation` picks the side —
## `0` auto (lock the side the phone is held in at the countdown, menus `sensor_landscape`), `1`
## camera left (`SCREEN_LANDSCAPE`, phone turned left), `2` camera right
## (`SCREEN_REVERSE_LANDSCAPE`, phone turned right); a fixed choice applies everywhere. The held side
## comes from `AndroidBridge.display_rotation()` (Godot's `screen_get_orientation()` only returns the
## requested mode). Desktop/unknown rotation -> `SCREEN_LANDSCAPE`.
## iPhone: Godot's `SCREEN_LANDSCAPE` puts the camera on the right (Android: left), so fixed choices
## swap; the held side is unknown there, so auto stays `sensor_landscape` instead of flipping it.
## Public (static): `Choice`, `orientation_for_rotation(rotation) -> int`,
## `fixed_orientation(choice, ios) -> int` (-1 = auto), `auto_lock_orientation(rotation, ios) -> int`,
## `lock_current_landscape() -> int`, `unlock()`, `apply(locked)`.
class_name OrientationLock
extends RefCounted

enum Choice { AUTO = 0, CAMERA_LEFT = 1, CAMERA_RIGHT = 2 }


## Android `Surface.ROTATION_270` = reverse landscape; everything else maps to landscape.
static func orientation_for_rotation(rotation: int) -> DisplayServer.ScreenOrientation:
	if rotation == 3:
		return DisplayServer.SCREEN_REVERSE_LANDSCAPE
	return DisplayServer.SCREEN_LANDSCAPE


## The orientation a fixed choice forces, or -1 for `AUTO`.
static func fixed_orientation(choice: int, ios: bool = OS.has_feature("ios")) -> int:
	match choice:
		Choice.CAMERA_LEFT:
			return DisplayServer.SCREEN_REVERSE_LANDSCAPE if ios else DisplayServer.SCREEN_LANDSCAPE
		Choice.CAMERA_RIGHT:
			return DisplayServer.SCREEN_LANDSCAPE if ios else DisplayServer.SCREEN_REVERSE_LANDSCAPE
	return -1


## Orientation for the round when the choice is `AUTO`.
static func auto_lock_orientation(rotation: int,
		ios: bool = OS.has_feature("ios")) -> DisplayServer.ScreenOrientation:
	return DisplayServer.SCREEN_SENSOR_LANDSCAPE if ios else orientation_for_rotation(rotation)


static func lock_current_landscape() -> DisplayServer.ScreenOrientation:
	var fixed: int = fixed_orientation(Tuning.get_int("controls.screen_orientation"))
	var orientation: DisplayServer.ScreenOrientation = auto_lock_orientation(
			AndroidBridge.display_rotation())
	if fixed >= 0:
		orientation = fixed as DisplayServer.ScreenOrientation
	DisplayServer.screen_set_orientation(orientation)
	return orientation


static func unlock() -> void:
	var fixed: int = fixed_orientation(Tuning.get_int("controls.screen_orientation"))
	if fixed >= 0:
		DisplayServer.screen_set_orientation(fixed as DisplayServer.ScreenOrientation)
	else:
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)


## Locked (in play) or free (menus / pause); no-op where the platform has no orientation.
static func apply(locked: bool) -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_ORIENTATION):
		return
	if locked:
		lock_current_landscape()
	else:
		unlock()
