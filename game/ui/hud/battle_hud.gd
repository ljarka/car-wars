## `hud:battle` (T-017b, specs/game-design.md §10, ADR 0016/0018): full Battle HUD composed from
## `HudTopBar`, `DriveControls`, `FaceCamPip` and `EdgeArrow`. Driven solely by `sim_event` and
## replicated snapshots (identical on Solo, Host and Guest).
## Public: `REF_ID`, `top_bar`, `face_cam`, `edge_arrow`, `coop` (`CoopHud` or null),
## `bind(host)`, `bind_combat(rig, slot)`, `bind_match(mc)`, `apply_hp(...)`, `apply_loadout(...)`, `set_score(...)`, `set_timer(...)`,
## `set_incoming_warning(on)`, `show_countdown(sec)`, `show_banner(text, dur_s)`.
class_name BattleHud
extends CanvasLayer

const REF_ID: String = "hud:battle"
const MORTAR_WARN_S: float = 1.8

var top_bar: HudTopBar = null
var face_cam: FaceCamPip = null
var edge_arrow: EdgeArrow = null
var coop: CoopHud = null

var _controls: DriveControls = null
var _controller: PlayerInputController = null
var _combat: CombatRig = null
var _match: MatchController = null
var _auth: Node = null
var _reader_cb: Callable = Callable()
var _fire_left: bool = true
var _edge_pad: float = -1.0
var _local_slot: int = 0
var _special_charges: int = 0
var _mortar_warn_left_s: float = 0.0
var _missile_warn: bool = false
var _last_real_ms: float = 0.0


func _ready() -> void:
	top_bar = $Root/TopBar as HudTopBar
	($Root/Card/Box/Text as Label).text = "%s · ∞" % tr(WeaponRegistry.label_key(WeaponRegistry.DEFAULT_WEAPON))
	($Root/Card/Box/Slots as Label).text = ""
	($Root/Card as Control).gui_input.connect(_on_card_gui_input)
	($Root/Special/Box/Label as Label).text = tr("HUD_SPECIAL")
	($Root/Special/Box/Charges as Label).text = "○"
	_controls = DriveControls.new()
	$Root.add_child(_controls)
	face_cam = FaceCamPip.new()
	face_cam.name = "FaceCamPip"
	$Root.add_child(face_cam)
	edge_arrow = EdgeArrow.new()
	edge_arrow.name = "EdgeArrow"
	$Root.add_child(edge_arrow)
	_last_real_ms = RealClock.now_ms()
	set_score(0, 0, Tuning.get_int("match.wins_needed"))


func _exit_tree() -> void:
	_unbind_authority()


func bind(host: Node) -> void:
	_local_slot = Authority.local_slot
	var meter: Callable = func() -> BoostMeter:
		return host.call("boost_meter", _local_slot) if is_instance_valid(host) else null
	_controller = host.get("controller") as PlayerInputController
	_controls.bind(_controller, meter)
	if face_cam != null:
		if host.get("is_networked") != null and not bool(host.get("is_networked")):
			face_cam.queue_free()
			face_cam = null
		else:
			face_cam.bind_controller(_controller)
	var cam: ChaseCamera = host.get("camera") as ChaseCamera
	var rig: CombatRig = host.get("combat") as CombatRig
	if rig != null and Teams.is_coop(rig.hulls.size()):
		coop = CoopHud.new()
		coop.name = "CoopHud"
		$Root.add_child(coop)
		coop.setup(rig, cam.camera, _local_slot, edge_arrow)
		top_bar.set_foe_color(CoopHud.FOE_COLOR)
	bind_combat(rig, _local_slot)
	var mc: MatchController = host.get("match_controller") as MatchController
	if mc != null:
		bind_match(mc)
	if coop == null and cam != null and host.has_method("get_car"):
		edge_arrow.set_targets(cam.camera, host.call("get_car", _local_slot) as Node3D,
				host.call("get_car", 1 - _local_slot) as Node3D)


func bind_combat(rig: CombatRig, local_slot: int = 0, authority: Node = null) -> void:
	_local_slot = local_slot
	_combat = rig
	_bind_authority(authority if authority != null else Authority)
	if _combat == null:
		return
	for h: DamageHull in _combat.hulls:
		if not h.hp_changed.is_connected(apply_hp):
			h.hp_changed.connect(apply_hp)
		apply_hp(h.slot, h.hp, h.max_hp)
	for l: WeaponLoadout in _combat.loadouts:
		if not l.loadout_changed.is_connected(_on_loadout_changed):
			l.loadout_changed.connect(_on_loadout_changed)
		_on_loadout_changed(l.slot, l.standard_id, l.standard_ammo, l.special_charges)
	_update_name_labels()


func bind_match(mc: MatchController) -> void:
	_match = mc
	if _match == null:
		return
	if not _match.countdown_tick.is_connected(show_countdown):
		_match.countdown_tick.connect(show_countdown)
	if not _match.round_ended.is_connected(_on_round_ended):
		_match.round_ended.connect(_on_round_ended)
	if not _match.phase_changed.is_connected(_on_phase_changed):
		_match.phase_changed.connect(_on_phase_changed)
	set_score(_match.host_wins, _match.guest_wins, Tuning.get_int("match.wins_needed"))


func apply_hp(slot: int, hp: int, max_hp: int) -> void:
	if slot == _local_slot:
		top_bar.show_hp(0, hp, max_hp)
	elif coop == null:
		top_bar.show_hp(1, hp, max_hp)
	elif slot != coop.partner:  # one bar for all bots; each also has a tag over its car
		top_bar.show_hp(1, coop.bots_hp().x, coop.bots_hp().y)


func apply_loadout(slot: int, weapon_id: int, ammo: int, charges: int, max_charges: int = 1) -> void:
	if slot != _local_slot:
		return
	var lbl: Label = $Root/Card/Box/Text as Label
	if WeaponRegistry.is_infinite(weapon_id):
		lbl.text = "%s · ∞" % tr(WeaponRegistry.label_key(weapon_id))
	elif weapon_id == WeaponRegistry.NONE:
		lbl.text = tr("HUD_EMPTY")
		var c: Control = $Root/Card as Control
		c.modulate = Color(1.4, 0.5, 0.4, 1.0)
		create_tween().set_ignore_time_scale(true).tween_property(c, "modulate", Color.WHITE, 0.2)
	else:
		lbl.text = "%s · %d" % [tr(WeaponRegistry.label_key(weapon_id)), ammo]
	($Root/Card/Box/Slots as Label).text = WeaponSlotsText.format(
			_combat.loadouts[slot] if _combat != null else null)
	_special_charges = charges
	var pips: String = ""
	for i: int in maxi(max_charges, 1):
		pips += ("●" if i < charges else "○") + (" " if i + 1 < maxi(max_charges, 1) else "")
	($Root/Special/Box/Charges as Label).text = pips
	($Root/Special as Control).modulate.a = 1.0 if charges > 0 else 0.55


func set_score(host_wins: int, guest_wins: int, wins_needed: int = 2) -> void:
	var my_w: int = host_wins if _team() == 0 else guest_wins
	var foe_w: int = guest_wins if _team() == 0 else host_wins
	top_bar.set_score(my_w, foe_w, wins_needed)


## 0 = Host / both players in co-op, 1 = Guest (`Teams`): the side `host_wins` / winners refer to.
func _team() -> int:
	return _local_slot if coop == null else 0


func set_timer(secs_left: float, sudden_death: bool = false) -> void:
	top_bar.set_timer(secs_left, sudden_death)


func set_incoming_warning(active: bool) -> void:
	_missile_warn = active
	top_bar.set_incoming(_missile_warn or _mortar_warn_left_s > 0.0)


func show_countdown(sec: int) -> void:
	top_bar.show_banner(tr("HUD_GO") if sec <= 0 else str(sec), 0.75)


func show_banner(text: String, dur_s: float = 1.4) -> void:
	top_bar.show_banner(text, dur_s)


func _process(_delta: float) -> void:
	var now: float = RealClock.now_ms()
	var dt: float = clampf((now - _last_real_ms) / 1000.0, 0.0, 0.1)
	_last_real_ms = now
	if _match != null:
		top_bar.set_timer(_match.round_time_left_s, _match.sudden_death)
	if _mortar_warn_left_s > 0.0:
		_mortar_warn_left_s = maxf(0.0, _mortar_warn_left_s - dt)
		top_bar.set_incoming(_missile_warn or _mortar_warn_left_s > 0.0)
	top_bar.step_real(dt, now)
	var sp: Control = $Root/Special as Control
	sp.pivot_offset = sp.size * 0.5
	sp.scale = Vector2.ONE * (1.0 + 0.05 * sin(now * 0.009)) if _special_charges > 0 else Vector2.ONE
	_sync_layout_and_zones()


func _sync_layout_and_zones() -> void:
	if _controller == null or not is_instance_valid(_controller) or _controller.zones == null:
		return
	var area: Rect2 = _controller.zones.safe_area
	if edge_arrow != null:
		edge_arrow.safe_area = area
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


func _on_loadout_changed(slot: int, weapon_id: int, ammo: int, special: int) -> void:
	var max_c: int = _combat.loadouts[slot].special_max_charges if (_combat != null and slot < _combat.loadouts.size()) else 1
	apply_loadout(slot, weapon_id, ammo, special, max_c)


func _on_sim_event(kind: StringName, data: Dictionary) -> void:
	if kind == &"pickup_collected" and int(data.get("player_slot", -1)) == _local_slot:
		var c: Control = $Root/Card as Control
		c.pivot_offset = c.size * 0.5
		c.scale = Vector2(1.18, 1.18)
		create_tween().set_ignore_time_scale(true).tween_property(c, "scale", Vector2.ONE, 0.2) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	elif kind == &"weapon_fired" and int(data.get("weapon_id", 0)) == WeaponRegistry.SKY_MORTAR \
			and int(data.get("player_slot", -1)) != _local_slot \
			and (coop == null or int(data.get("player_slot", -1)) != coop.partner):
		_mortar_warn_left_s = MORTAR_WARN_S
		top_bar.set_incoming(true)
	elif kind == &"hit_confirmed" and int(data.get("hp_after", 1)) <= 0:
		show_banner(tr("HUD_KO") if coop == null else tr(coop.ko_key(int(data.get("target", -1)))), 1.6)
	elif kind == &"round_over":
		set_score(int(data.get("host_wins", 0)), int(data.get("guest_wins", 0)),
				Tuning.get_int("match.wins_needed"))


func _on_round_ended(winner: int, host_w: int, guest_w: int, over: bool) -> void:
	set_score(host_w, guest_w, Tuning.get_int("match.wins_needed"))
	var won: bool = winner == _team()
	var key: String = ("HUD_VICTORY" if won else ("HUD_ROUND_DRAW" if winner < 0 else "HUD_DEFEAT")) if over \
			else ("HUD_ROUND_WIN" if won else ("HUD_ROUND_DRAW" if winner < 0 else "HUD_ROUND_LOSS"))
	top_bar.show_banner(tr(key), 2.2)


func _on_phase_changed(p: MatchController.Phase) -> void:
	if p == MatchController.Phase.SUDDEN_DEATH:
		top_bar.show_banner(tr("HUD_SUDDEN_DEATH"), 1.8)


func _read_snapshot(_playout: SnapshotState, newest: SnapshotState) -> void:
	set_incoming_warning(newest.has_flag(_local_slot, SnapshotState.Flag.MISSILE_LOCKED_WARNING))


func _bind_authority(auth: Node) -> void:
	_unbind_authority()
	_auth = auth
	if _auth == null:
		return
	_auth.sim_event.connect(_on_sim_event)
	_reader_cb = Callable(self, "_read_snapshot")
	_auth.register_snapshot_reader(_reader_cb)


func _unbind_authority() -> void:
	if _auth != null and is_instance_valid(_auth):
		if _auth.sim_event.is_connected(_on_sim_event):
			_auth.sim_event.disconnect(_on_sim_event)
		if _reader_cb.is_valid():
			_auth.unregister_snapshot_reader(_reader_cb)
	_auth = null


func _update_name_labels() -> void:
	if _combat == null or _combat.pool == null:
		return
	var me: ChassisPhysics = _combat.pool.car(_local_slot)
	var foe: ChassisPhysics = _combat.pool.car(1 - _local_slot)
	var p1: String = "%s (%s)" % [tr("HUD_P1"), tr(VehicleRegistry.name_key(me.vehicle_id))] if (me != null and is_instance_valid(me)) else tr("HUD_P1")
	var p2: String = "%s (%s)" % [tr("HUD_P2"), tr(VehicleRegistry.name_key(foe.vehicle_id))] if (foe != null and is_instance_valid(foe)) else tr("HUD_P2")
	top_bar.set_names(p1, p2 if coop == null else tr("HUD_BOTS"))


func _on_card_gui_input(event: InputEvent) -> void:
	if _controller == null or not is_instance_valid(_controller):
		return
	if (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed) \
			or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT):
		_controller.trigger_weapon_cycle()


func _mirror(node: Control, from: float, to: float) -> void:
	var side: float = 0.0 if _fire_left else 1.0
	node.anchor_left = side
	node.anchor_right = side
	node.offset_left = from if _fire_left else -to
	node.offset_right = to if _fire_left else -from
