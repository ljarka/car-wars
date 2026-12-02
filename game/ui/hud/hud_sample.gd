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
var _combat: CombatRig = null
var _fire_left: bool = true
var _edge_pad: float = -1.0
var _local_slot: int = 0


func _ready() -> void:
	($Root/P1/Name as Label).text = tr("HUD_P1")
	($Root/P2/Name as Label).text = tr("HUD_P2")
	($Root/Card/Box/Text as Label).text = "%s · ∞" % tr(WeaponRegistry.label_key(WeaponRegistry.DEFAULT_WEAPON))
	($Root/Card/Box/Slots as Label).text = ""
	($Root/Card as Control).gui_input.connect(_on_card_gui_input)
	($Root/Special/Label as Label).text = tr("HUD_SPECIAL")
	_controls = DriveControls.new()
	$Root.add_child(_controls)
	face_cam = FaceCamPip.new()
	face_cam.name = "FaceCamPip"
	$Root.add_child(face_cam)


## Live values from a sandbox (`controller`, `boost_meter(0)`, `combat` HP & weapon state).
func bind(sandbox: Node) -> void:
	_local_slot = Authority.local_slot
	var meter: Callable = func() -> BoostMeter:
		return sandbox.call("boost_meter", _local_slot) if is_instance_valid(sandbox) else null
	_controller = sandbox.get("controller")
	_controls.bind(_controller, meter)
	if face_cam != null:
		face_cam.bind_controller(_controller)
	bind_combat(sandbox.get("combat") as CombatRig, _local_slot)


func bind_combat(rig: CombatRig, local_slot: int = 0) -> void:
	_local_slot = local_slot
	_combat = rig
	if _combat == null:
		return
	for h: DamageHull in _combat.hulls:
		if not h.hp_changed.is_connected(_on_hp_changed):
			h.hp_changed.connect(_on_hp_changed)
		_on_hp_changed(h.slot, h.hp, h.max_hp)
	for l: WeaponLoadout in _combat.loadouts:
		if not l.loadout_changed.is_connected(_on_loadout_changed):
			l.loadout_changed.connect(_on_loadout_changed)
		_on_loadout_changed(l.slot, l.standard_id, l.standard_ammo, l.special_charges)
	_update_name_labels()


func _update_name_labels() -> void:
	if _combat == null or _combat.pool == null:
		return
	var other_slot: int = 1 - _local_slot
	var me: ChassisPhysics = _combat.pool.car(_local_slot)
	var foe: ChassisPhysics = _combat.pool.car(other_slot)
	var p1_lbl: Label = $Root/P1/Name as Label
	if p1_lbl != null and me != null and is_instance_valid(me):
		p1_lbl.text = "%s (%s)" % [tr("HUD_P1"), tr(VehicleRegistry.name_key(me.vehicle_id))]
	var p2_lbl: Label = $Root/P2/Name as Label
	if p2_lbl != null and foe != null and is_instance_valid(foe):
		p2_lbl.text = "%s (%s)" % [tr("HUD_P2"), tr(VehicleRegistry.name_key(foe.vehicle_id))]


func _on_hp_changed(slot: int, hp: int, max_hp: int) -> void:
	var bar: ProgressBar = ($Root/P1/Hp if slot == _local_slot else $Root/P2/Hp) as ProgressBar
	if bar != null:
		bar.max_value = maxf(1.0, float(max_hp))
		bar.value = float(hp)


func _on_loadout_changed(slot: int, weapon_id: int, ammo: int, special: int) -> void:
	if slot != _local_slot:
		return
	var lbl: Label = $Root/Card/Box/Text as Label
	if lbl != null:
		if WeaponRegistry.is_infinite(weapon_id):
			lbl.text = "%s · ∞" % tr(WeaponRegistry.label_key(weapon_id))
		elif weapon_id == WeaponRegistry.NONE:
			lbl.text = tr("HUD_EMPTY")
		else:
			lbl.text = "%s · %d" % [tr(WeaponRegistry.label_key(weapon_id)), ammo]
	var slots_lbl: Label = $Root/Card/Box/Slots as Label
	if slots_lbl != null:
		slots_lbl.text = _format_inventory_slots(slot)
	($Root/Special/Label as Label).text = "%s\n×%d" % [tr("HUD_SPECIAL"), special]
	($Root/Special as Control).modulate.a = 1.0 if special > 0 else 0.55


func _format_inventory_slots(slot: int) -> String:
	if _combat == null or slot < 0 or slot >= _combat.loadouts.size():
		return ""
	var lo: WeaponLoadout = _combat.loadouts[slot]
	if lo.inventory.is_empty():
		return ""
	var parts: PackedStringArray = PackedStringArray()
	for i: int in lo.inventory.size():
		var e: Dictionary = lo.inventory[i]
		var short_name: String = tr(WeaponRegistry.label_key(int(e["id"]))).substr(0, 4).to_upper()
		var tag: String = "%s:%d" % [short_name, int(e["ammo"])]
		parts.append("[%s]" % tag if i == lo.active_index else tag)
	var mg_short: String = tr(WeaponRegistry.label_key(WeaponRegistry.DEFAULT_WEAPON)).substr(0, 2).to_upper()
	parts.append("[%s:∞]" % mg_short if lo.active_index < 0 else "%s:∞" % mg_short)
	return "  ".join(parts)


func _on_card_gui_input(event: InputEvent) -> void:
	if _controller == null or not is_instance_valid(_controller):
		return
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	if touch != null and touch.pressed:
		_controller.trigger_weapon_cycle()
		return
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		_controller.trigger_weapon_cycle()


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

