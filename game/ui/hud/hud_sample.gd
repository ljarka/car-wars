## `hud:sample` (T-007c look target, ADR 0016 item 4): one themed HUD strip — HP bars, timer and
## round pips (mock), Standard weapon card (`EMPTY`), the golden Special button and the live
## driving controls (`DriveControls`: throttle slider / stick whose knob is the Boost meter + tilt
## gauge; live from a `Sandbox`). The real HUD is built in T-017a from
## these styles. Public: `REF_ID`, `bind(sandbox)`.
extends CanvasLayer

const REF_ID: String = "hud:sample"

var _controls: DriveControls = null


func _ready() -> void:
	($Root/P1/Name as Label).text = tr("HUD_P1")
	($Root/P2/Name as Label).text = tr("HUD_P2")
	($Root/Card/Text as Label).text = tr("HUD_EMPTY")
	($Root/Special/Label as Label).text = tr("HUD_SPECIAL")
	_controls = DriveControls.new()
	$Root.add_child(_controls)


## Live values from a sandbox (`controller`, `boost_meter(0)` for the knob fill).
func bind(sandbox: Node) -> void:
	var meter: Callable = func() -> BoostMeter:
		return sandbox.call("boost_meter", 0) if is_instance_valid(sandbox) else null
	_controls.bind(sandbox.get("controller"), meter)

