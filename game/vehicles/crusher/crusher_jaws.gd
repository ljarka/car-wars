## Crusher presentation (T-013): the hydraulic jaw over the `CompactorBay` (rests folded flat on the
## container roof; animations in
## `jaws_anim.tres`: `open`, `close`, `snap`, `grind`, `release`), hazard strobes on the cab roof (soft
## slow pulse, faster while the Compactor is busy) and crush sparks. Driven only by `compactor_grab` events for its
## own slot, so Host and Guest look the same. Visual only.
## Public: `bind(authority, slot)`, `phase` (last presented phase), `busy`.
extends Node3D

const STROBE_SLOW_HZ: float = 0.7
const STROBE_FAST_HZ: float = 2.5
const STROBE_ON_ENERGY: float = 0.9
const LENS_ON_ENERGY: float = 2.2
const LENS_OFF_ENERGY: float = 0.25
## Sparks where the jaw meets the victim (Visual space, over the `CompactorBay`).
const SPARKS_POS: Vector3 = Vector3(0.0, 2.1, -3.4)

var phase: String = ""
var busy: bool = false

var _auth: Node = null
var _slot: int = -1
var _blink_t: float = 0.0
var _damage_stage: int = 0
var _sparks: GPUParticles3D = null
var _armed: bool = false
var _hide_after_s: float = -1.0
var _pitch_deg: float = 0.0
var _pitch_vel: float = 0.0
var _dip_m: float = 0.0
var _dip_vel: float = 0.0
var _grind_t: float = 0.0
var _wheels: Array[Dictionary] = []
var _mounts: Array[Dictionary] = []
var _visual_rest_y: float = 0.0

@onready var _visual: Node3D = get_parent() as Node3D
@onready var _anim: AnimationPlayer = $JawAnim
@onready var _arm_parts: Array[Node3D] = [$Hinge, $ArmL, $ArmR]
@onready var _strobes: Array[OmniLight3D] = [$StrobeL, $StrobeR]
@onready var _lenses: Array[MeshInstance3D] = [$StrobeL/Lens, $StrobeR/Lens]


func _ready() -> void:
	_anim.play(&"jaws/open")
	_sparks = DamageVfx.build_sparks(self)
	_sparks.position = SPARKS_POS
	_apply_tread_plate()
	_build_gantry()
	_cache_suspension_rig.call_deferred()
	_sync_arm_visibility()


## Caches wheel rest heights + car weapon mounts so pitching `Visual` moves body, mirrors, jaws,
## and all mounted weapons rigidly together while keeping all 4 tyres planted on the ground.
func _cache_suspension_rig() -> void:
	_wheels.clear()
	_mounts.clear()
	if _visual == null:
		return
	_visual_rest_y = _visual.position.y
	var model: Node3D = _visual.get_node_or_null("Model") as Node3D
	if model != null:
		for ch: Node in model.get_children():
			if ch is Node3D and ch.name.begins_with("wheel"):
				var w: Node3D = ch as Node3D
				_wheels.append({"node": w, "y": w.position.y, "z_vis": -1.1 * w.position.z})
	var car: Node = _visual.get_parent()
	if car != null:
		for mname: String in ["HoodMount", "RoofMount", "TrunkMount", "LeftMount", "RightMount"]:
			var m: Node3D = car.get_node_or_null(mname) as Node3D
			if m != null:
				_mounts.append({"node": m, "pos": m.position})


## Applies a procedural diamond-plate (anti-slip steel) albedo + normal texture to the jaw's
## steel and painted-hazard materials using world-aligned triplanar mapping.
func _apply_tread_plate() -> void:
	var tex: ImageTexture = _make_diamond_plate_tex(false)
	var nrm: ImageTexture = _make_diamond_plate_tex(true)
	var seen: Dictionary = {}
	for node: Node in [$Hinge, $ArmL, $ArmR]:
		var stack: Array[Node] = [node]
		while not stack.is_empty():
			var cur: Node = stack.pop_back()
			if cur is MeshInstance3D and (cur as MeshInstance3D).mesh != null:
				var m: StandardMaterial3D = (cur as MeshInstance3D).mesh.surface_get_material(0) as StandardMaterial3D
				if m != null and not seen.has(m) and m.albedo_color.g > 0.25 and m.roughness > 0.3:
					seen[m] = true
					m.albedo_texture = tex
					m.normal_enabled = true
					m.normal_texture = nrm
					m.normal_scale = 1.4
					m.uv1_triplanar = true
					m.uv1_scale = Vector3(2.8, 2.8, 2.8)
			for ch: Node in cur.get_children():
				stack.append(ch)
	_plate_model_decks(($ArmL as MeshInstance3D).mesh.surface_get_material(0))


## The model's `tread_plate` surfaces (rear step deck over the bumper) wear the arm's diamond plate.
func _plate_model_decks(plate: Material) -> void:
	var model: Node3D = _visual.get_node_or_null("Model") as Node3D if _visual != null else null
	if model == null or plate == null:
		return
	for mesh_node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = mesh_node as MeshInstance3D
		for i: int in mi.mesh.get_surface_count() if mi.mesh != null else 0:
			var m: Material = mi.mesh.surface_get_material(i)
			if m != null and m.resource_name == "tread_plate":
				mi.set_surface_override_material(i, plate)


static func _make_diamond_plate_tex(as_normal: bool) -> ImageTexture:
	const S: int = 64
	var img: Image = Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y: int in S:
		for x: int in S:
			var gx: float = fmod(float(x) / 16.0, 2.0)
			var gy: float = fmod(float(y) / 16.0, 2.0)
			var cell: int = (int(gx) + int(gy)) % 2
			var u: float = fmod(gx, 1.0) - 0.5
			var v: float = fmod(gy, 1.0) - 0.5
			var a: float = (u + v) * 0.707 if cell == 0 else (u - v) * 0.707
			var b: float = (-u + v) * 0.707 if cell == 0 else (u + v) * 0.707
			var d: float = maxf(absf(a) / 0.34 + absf(b) / 0.13, 0.0)
			var h: float = clampf(1.0 - d, 0.0, 1.0)
			if as_normal:
				var nx: float = clampf(0.5 + (a if h > 0.0 else 0.0) * 1.4, 0.0, 1.0)
				var ny: float = clampf(0.5 + (b if h > 0.0 else 0.0) * 1.4, 0.0, 1.0)
				img.set_pixel(x, y, Color(nx, ny, 1.0, 1.0))
			else:
				var shade: float = 0.76 + 0.24 * h - 0.04 * float((x ^ y) & 3) / 3.0
				img.set_pixel(x, y, Color(shade, shade, shade, 1.0))
	return ImageTexture.create_from_image(img)


func _build_gantry() -> void:
	var mat: Material = ($ArmL as MeshInstance3D).mesh.surface_get_material(0)
	_add_gantry_part(Vector3(1.74, 0.12, 0.12), Vector3(0.0, 2.0, -1.9), Vector3.ZERO, mat)
	for sx: float in [-1.0, 1.0]:
		# Heavy steel tower bolted onto the front of the cargo container behind the cab (clear of all glass).
		_add_gantry_part(Vector3(0.16, 1.05, 0.24), Vector3(sx * 0.82, 1.48, -0.58), Vector3.ZERO, mat)
		# Low roof-edge saddle bracket on the outer top edge of the cab roof (above window line).
		_add_gantry_part(Vector3(0.12, 0.28, 0.24), Vector3(sx * 0.78, 1.79, -1.24), Vector3.ZERO, mat)
		# Short angled roof gusset from roof saddle up-forward to the boom tip (above windshield).
		_add_gantry_part(Vector3(0.09, 0.09, 0.54), Vector3(sx * 0.80, 1.84, -1.56), Vector3(0.46, 0.0, 0.0), mat)


func _add_gantry_part(sz: Vector3, pos: Vector3, rot: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	mi.layers = 2
	mi.position = pos
	mi.rotation = rot
	add_child(mi)
	_arm_parts.append(mi)


func set_armed(armed: bool) -> void:
	_armed = armed
	if _armed or busy:
		_hide_after_s = -1.0
	_sync_arm_visibility()


func _sync_arm_visibility() -> void:
	var show_arm: bool = _armed or busy or _hide_after_s > 0.0
	for p: Node3D in _arm_parts:
		if p != null and is_instance_valid(p):
			p.visible = show_arm


func bind(authority: Node, slot: int) -> void:
	if _auth != null and is_instance_valid(_auth) and _auth.sim_event.is_connected(_on_sim_event):
		_auth.sim_event.disconnect(_on_sim_event)
	_auth = authority
	_slot = slot
	if _auth != null:
		_auth.sim_event.connect(_on_sim_event)


func _exit_tree() -> void:
	bind(null, -1)


func apply_damage_stage(stage: int) -> void:
	_damage_stage = stage
	rotation_degrees.z = 0.0 if stage <= 0 else (2.5 if stage == 1 else (5.0 if stage == 2 else 9.0))
	if _sparks != null and not busy:
		_sparks.emitting = stage == 3


func _process(delta: float) -> void:
	if _hide_after_s > 0.0:
		_hide_after_s -= delta
		if _hide_after_s <= 0.0:
			_hide_after_s = -1.0
			_sync_arm_visibility()
	# Damped suspension spring on `Visual` + weapon mounts; wheels counter-shift to stay on ground.
	if absf(_pitch_deg) > 0.01 or absf(_pitch_vel) > 0.01 or absf(_dip_m) > 0.001 \
			or absf(_dip_vel) > 0.001 or phase == "crush":
		_pitch_vel += (-125.0 * _pitch_deg - 11.0 * _pitch_vel) * delta
		_pitch_deg = clampf(_pitch_deg + _pitch_vel * delta, -3.2, 3.2)
		_dip_vel += (-140.0 * _dip_m - 12.0 * _dip_vel) * delta
		_dip_m = clampf(_dip_m + _dip_vel * delta, -0.14, 0.04)
		var rumble: float = 0.0
		if phase == "crush":
			_grind_t += delta * 36.0
			rumble = sin(_grind_t) * 0.55
		var p_deg: float = _pitch_deg + rumble
		var p_rad: float = deg_to_rad(p_deg)
		_apply_suspension(p_deg, p_rad, _dip_m)
	elif _visual != null and is_instance_valid(_visual) and _visual.rotation_degrees.x != 0.0:
		_apply_suspension(0.0, 0.0, 0.0)
	_blink_t += delta * (STROBE_FAST_HZ if (busy or _damage_stage >= 2) else STROBE_SLOW_HZ)
	for i: int in _strobes.size():
		# Soft alternating pulse (no hard on/off flicker): sin² of the blink phase, half a cycle apart.
		var pulse: float = pow(maxf(0.0, sin((_blink_t + 0.5 * i) * TAU)), 2.0)
		_strobes[i].light_energy = STROBE_ON_ENERGY * pulse
		(_lenses[i].material_override as StandardMaterial3D).emission_energy_multiplier = \
				lerpf(LENS_OFF_ENERGY, LENS_ON_ENERGY, pulse)


func _apply_suspension(p_deg: float, p_rad: float, dip: float) -> void:
	if _visual == null or not is_instance_valid(_visual):
		return
	_visual.rotation_degrees.x = p_deg
	_visual.position.y = _visual_rest_y + dip
	var sin_p: float = sin(p_rad)
	for w: Dictionary in _wheels:
		var wn: Node3D = w["node"] as Node3D
		if wn != null and is_instance_valid(wn):
			_visual.call(&"set_wheel_bias", wn, (-dip + float(w["z_vis"]) * sin_p) / 1.1)
	var pivot := Vector3(0.0, _visual_rest_y, 0.0)
	var rot := Basis(Vector3.RIGHT, p_rad)
	for m: Dictionary in _mounts:
		var mn: Node3D = m["node"] as Node3D
		if mn != null and is_instance_valid(mn):
			var base_pos: Vector3 = m["pos"] as Vector3
			mn.position = pivot + rot * (base_pos - pivot) + Vector3(0.0, dip, 0.0)
			mn.rotation_degrees.x = p_deg


func _on_sim_event(kind: StringName, data: Dictionary) -> void:
	if kind != &"compactor_grab" or int(data.get("crusher_slot", -1)) != _slot:
		return
	phase = str(data.get("phase", ""))
	match phase:
		"whiff":
			_pitch_vel -= 18.0
			_dip_vel -= 0.75
			_anim.play(&"jaws/snap")
			_anim.queue(&"jaws/open")
		"grab":
			busy = true
			_hide_after_s = -1.0
			_pitch_vel -= 22.0
			_dip_vel -= 1.05
			_sync_arm_visibility()
			_anim.play(&"jaws/close")
		"crush":
			_pitch_vel -= 10.0
			_dip_vel -= 0.55
			_anim.play(&"jaws/grind")
			_sparks.emitting = true
		"eject", "cancel", "release":
			busy = false
			_sparks.emitting = false
			_pitch_vel += 20.0
			_dip_vel -= 0.70
			_anim.play(&"jaws/release")
			_anim.queue(&"jaws/open")
			if not _armed:
				_hide_after_s = 0.45
			_sync_arm_visibility()
