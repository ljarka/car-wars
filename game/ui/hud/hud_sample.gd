## `hud:sample` (T-007c look target, ADR 0016 item 4): one themed HUD strip — HP bars, timer and
## round pips (mock), the Boost bar (live from a `Sandbox`),
## Standard weapon card (`EMPTY`), the golden Special button and the live driving controls
## (`DriveControls`: throttle slider / stick + tilt gauge). The real HUD is built in T-017a from
## these styles. Public: `REF_ID`, `bind(sandbox)`.
extends CanvasLayer

const REF_ID: String = "hud:sample"

var _sandbox: Node = null
var _controls: DriveControls = null

@onready var _boost_bar: ProgressBar = $Root/Gear/Boost


func _ready() -> void:
	($Root/P1/Name as Label).text = tr("HUD_P1")
	($Root/P2/Name as Label).text = tr("HUD_P2")
	($Root/Card/Text as Label).text = tr("HUD_EMPTY")
	($Root/Special/Label as Label).text = tr("HUD_SPECIAL")
	_boost_bar.max_value = Tuning.get_float("driving.boost_meter_max")
	_controls = DriveControls.new()
	$Root.add_child(_controls)


## Live values from a sandbox (`boost_meter(slot)`, `controller`).
func bind(sandbox: Node) -> void:
	_sandbox = sandbox
	_controls.bind(sandbox.get("controller"))


func _process(_delta: float) -> void:
	if _sandbox == null or not is_instance_valid(_sandbox):
		return
	var meter: BoostMeter = _sandbox.call("boost_meter", 0)
	_boost_bar.value = meter.value
