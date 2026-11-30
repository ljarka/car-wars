## `hud:sample` (T-007c look target, ADR 0016 item 4): one themed HUD strip — HP bars, timer and
## round pips (mock), the `R / STOP / DRIVE / BOOST` pill + Boost bar (live from a `Sandbox`),
## Standard weapon card (`EMPTY`), the golden Special button and the live driving controls
## (`DriveControls`: throttle slider / stick + tilt gauge). The real HUD is built in T-017a from
## these styles. Public: `REF_ID`, `bind(sandbox)`.
extends CanvasLayer

const REF_ID: String = "hud:sample"
const GEAR_KEYS: Array[String] = ["HUD_GEAR_R", "HUD_GEAR_STOP", "HUD_GEAR_DRIVE", "HUD_GEAR_BOOST"]
const DIM: Color = Color(1, 1, 1, 0.35)
const ACTIVE: Color = Color(1, 0.62, 0.12, 1)
const GEAR_FONT: int = 30

var _sandbox: Node = null
var _gears: Array[Label] = []
var _controls: DriveControls = null

@onready var _boost_bar: ProgressBar = $Root/Gear/Boost
@onready var _pill: HBoxContainer = $Root/Gear/Pill


func _ready() -> void:
	($Root/P1/Name as Label).text = tr("HUD_P1")
	($Root/P2/Name as Label).text = tr("HUD_P2")
	($Root/Card/Text as Label).text = tr("HUD_EMPTY")
	($Root/Special/Label as Label).text = tr("HUD_SPECIAL")
	for key: String in GEAR_KEYS:
		var l: Label = Label.new()
		l.theme_type_variation = &"HudLabel"
		l.add_theme_font_size_override(&"font_size", GEAR_FONT)
		l.text = tr(key)
		l.modulate = DIM
		_pill.add_child(l)
		_gears.append(l)
	_boost_bar.max_value = Tuning.get_float("driving.boost_meter_max")
	_controls = DriveControls.new()
	$Root.add_child(_controls)


## Live values from a sandbox (`boost_meter(slot)`, `controller.throttle`, `get_car(slot)`).
func bind(sandbox: Node) -> void:
	_sandbox = sandbox
	_controls.bind(sandbox.get("controller"))


func _process(_delta: float) -> void:
	if _sandbox == null or not is_instance_valid(_sandbox):
		return
	var meter: BoostMeter = _sandbox.call("boost_meter", 0)
	_boost_bar.value = meter.value
	var controller: PlayerInputController = _sandbox.get("controller")
	var car: ChassisPhysics = _sandbox.call("get_car", 0)
	var throttle: float = controller.current_input().throttle
	var active: int = 1  # STOP (also while braking)
	if throttle > 0.0:
		active = 2
	elif throttle < 0.0 and car.forward_speed() <= Tuning.get_float("driving.brake_to_reverse_speed_mps"):
		active = 0
	if car.boosting:
		active = GEAR_KEYS.size() - 1
	for i: int in _gears.size():
		_gears[i].modulate = ACTIVE if i == active else DIM
