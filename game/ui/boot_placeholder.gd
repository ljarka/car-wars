## Boot placeholder (T-001/T-002): the main scene until the Title menu exists (T-019).
## Shows the translated title, engine version and — for the T-002 phone check — the real display
## rotation from `AndroidBridge` (refreshed every 0.5 s); a tap plays a short test vibration.
## No public API.
extends Control

const ROTATION_NAMES: PackedStringArray = ["0°", "90°", "180°", "270°"]
## Diagnostic test pulse (ms / amplitude 0–255); not gameplay haptics (those live in tuning, T-005).
const TEST_TIMINGS_MS: PackedInt32Array = [0, 60, 80, 120]
const TEST_AMPLITUDES: PackedInt32Array = [0, 255, 0, 160]

@onready var _title: Label = $Center/Box/Title
@onready var _subtitle: Label = $Center/Box/Subtitle
@onready var _platform: Label = $Center/Box/Platform
@onready var _timer: Timer = $RotationTimer


func _ready() -> void:
	_title.text = tr("BOOT_TITLE")
	var info: Dictionary = Engine.get_version_info()
	_subtitle.text = "%s — Godot %s" % [tr("BOOT_SUBTITLE"), info.get("string", "?")]
	_timer.timeout.connect(_refresh_platform)
	_refresh_platform()


func _gui_input(event: InputEvent) -> void:
	# A touch also arrives as an emulated mouse click: vibrate once per tap (touch on phones,
	# mouse click only on devices without a touchscreen).
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	var click: InputEventMouseButton = event as InputEventMouseButton
	var tapped: bool = touch != null and touch.pressed
	if click != null and click.pressed and not DisplayServer.is_touchscreen_available():
		tapped = true
	if tapped:
		AndroidBridge.vibrate_waveform(TEST_TIMINGS_MS, TEST_AMPLITUDES, -1)


func _refresh_platform() -> void:
	var rotation_index: int = AndroidBridge.display_rotation()
	var rotation_text: String = "—"
	if rotation_index >= 0 and rotation_index < ROTATION_NAMES.size():
		rotation_text = ROTATION_NAMES[rotation_index]
	_platform.text = "%s · %s" % [tr("BOOT_ROTATION") % rotation_text, tr("BOOT_TAP_HINT")]
