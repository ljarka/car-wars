## `hud:sample` (T-007c look target, ADR 0016 item 4): one themed HUD strip — HP bars, timer and
## round pips (mock), Standard weapon card (`EMPTY`), the golden Special button and the live
## driving controls (`DriveControls`: throttle slider / stick whose knob is the Boost meter + tilt
## gauge; live from a `Sandbox`). Special + weapon card follow the fire side (the camera side,
## `TouchZones.drive_on_right`). The real HUD is built in T-017a from these styles. Public: `REF_ID`, `bind(sandbox)`.
extends CanvasLayer

const REF_ID: String = "hud:sample"

var _controls: DriveControls = null
var face_cam: FaceCamPip = null
var _controller: PlayerInputController = null
var _fire_left: bool = true
var _edge_pad: float = -1.0


func _ready() -> void:
	($Root/P1/Name as Label).text = tr("HUD_P1")
	($Root/P2/Name as Label).text = tr("HUD_P2")
	($Root/Card/Text as Label).text = tr("HUD_EMPTY")
	($Root/Special/Label as Label).text = tr("HUD_SPECIAL")
	_controls = DriveControls.new()
	$Root.add_child(_controls)
	face_cam = FaceCamPip.new()
	face_cam.name = "FaceCamPip"
	$Root.add_child(face_cam)


## Live values from a sandbox (`controller`, `boost_meter(0)` for the knob fill).
func bind(sandbox: Node) -> void:
	var meter: Callable = func() -> BoostMeter:
		return sandbox.call("boost_meter", 0) if is_instance_valid(sandbox) else null
	_controller = sandbox.get("controller")
	_controls.bind(_controller, meter)
	if face_cam != null:
		face_cam.bind_controller(_controller)


func _process(_delta: float) -> void:
	if _controller == null or not is_instance_valid(_controller) or _controller.zones == null:
		return
	var area: Rect2 = _controller.zones.safe_area
	var vis: Rect2 = get_viewport().get_visible_rect()
	var left_pad: float = maxf(48.0, area.position.x + 16.0)
	var right_pad: float = maxf(48.0, (vis.end.x - area.end.x) + 16.0) if vis.size.x > 0.0 else 48.0
	var pad: float = left_pad if _controller.zones.drive_on_right else right_pad
	if _controller.zones.drive_on_right != _fire_left or absf(pad - _edge_pad) > 0.5:
		_fire_left = _controller.zones.drive_on_right
		_edge_pad = pad
		_mirror($Root/Special as Control, pad, pad + 180.0)
		_mirror($Root/Card as Control, pad + 220.0, pad + 600.0)
	var sp: Rect2 = ($Root/Special as Control).get_global_rect()
	if sp.size.x > 1.0:
		var bsize: float = sp.size.x * 0.92
		_controller.zones.special_rect = sp
		_controller.zones.boost_rect = Rect2(
				Vector2(sp.get_center().x - bsize * 0.5, sp.position.y - 28.0 - bsize),
				Vector2(bsize, bsize))


## Places `node` `from`..`to` px from the fire-side screen edge (bottom anchors kept).
func _mirror(node: Control, from: float, to: float) -> void:
	var side: float = 0.0 if _fire_left else 1.0
	node.anchor_left = side
	node.anchor_right = side
	node.offset_left = from if _fire_left else -to
	node.offset_right = to if _fire_left else -from

