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

@onready var _anim: AnimationPlayer = $JawAnim
@onready var _arm_parts: Array[Node3D] = [$Hinge, $ArmL, $ArmR]
@onready var _strobes: Array[OmniLight3D] = [$StrobeL, $StrobeR]
@onready var _lenses: Array[MeshInstance3D] = [$StrobeL/Lens, $StrobeR/Lens]


func _ready() -> void:
	_anim.play(&"jaws/open")
	_sparks = DamageVfx.build_sparks(self)
	_sparks.position = SPARKS_POS
	_build_gantry()
	_sync_arm_visibility()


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
	_blink_t += delta * (STROBE_FAST_HZ if (busy or _damage_stage >= 2) else STROBE_SLOW_HZ)
	for i: int in _strobes.size():
		# Soft alternating pulse (no hard on/off flicker): sin² of the blink phase, half a cycle apart.
		var pulse: float = pow(maxf(0.0, sin((_blink_t + 0.5 * i) * TAU)), 2.0)
		_strobes[i].light_energy = STROBE_ON_ENERGY * pulse
		(_lenses[i].material_override as StandardMaterial3D).emission_energy_multiplier = \
				lerpf(LENS_OFF_ENERGY, LENS_ON_ENERGY, pulse)


func _on_sim_event(kind: StringName, data: Dictionary) -> void:
	if kind != &"compactor_grab" or int(data.get("crusher_slot", -1)) != _slot:
		return
	phase = str(data.get("phase", ""))
	match phase:
		"whiff":
			_anim.play(&"jaws/snap")
			_anim.queue(&"jaws/open")
		"grab":
			busy = true
			_hide_after_s = -1.0
			_sync_arm_visibility()
			_anim.play(&"jaws/close")
		"crush":
			_anim.play(&"jaws/grind")
			_sparks.emitting = true
		"eject", "cancel", "release":
			busy = false
			_sparks.emitting = false
			_anim.play(&"jaws/release")
			_anim.queue(&"jaws/open")
			if not _armed:
				_hide_after_s = 0.45
			_sync_arm_visibility()
