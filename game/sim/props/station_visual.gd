## Presentation of a `DestructibleStation` (T-048): the five gas_station GLB pieces in one local
## frame (Godot = Blender (x, z, -y): office centre (5, -4), canopy (-4, 3), sign (-10, 7)), and the
## car-like damage stages: LIGHT = glass blown out, canopy lights / neon dead; SMOKING = soot +
## grey smoke from the roof; BURNING = char, fire in the office and on the canopy, black smoke,
## flickering light, canopy and sign sagging; WRECKED = intact pieces hidden, burnt ruin shown, the
## charred canopy deck falls from its height onto the buckled posts (`FALL_S`, accelerating, small
## bounce), fire + black smoke die down over `RUIN_FIRE_S`. Local only; driven by the station.
## Public: `stage`, `canopy_tilt_deg`, `build()`, `apply_stage(stage)`, `deck_fall()`, static
## `fall_pose(u)`, `smoke_emitting()`,
## `fire_emitting()`, `ruin_visible()`.
class_name StationVisual
extends Node3D

const KIT: String = "res://assets/generated/arena_kit/"
const CANOPY_PIVOT: Vector3 = Vector3(-4.0, 0.0, 1.0)   # back posts line: the front sags down
const SIGN_PIVOT: Vector3 = Vector3(-10.0, 0.0, 7.0)
const ROOF: Vector3 = Vector3(5.0, 4.0, -4.0)
const WINDOW: Vector3 = Vector3(2.4, 1.4, -1.6)
const CANOPY_TOP: Vector3 = Vector3(-4.0, 5.4, 3.0)
const RUIN_FIRE_S: float = 14.0
const DECK_CENTRE: Vector3 = Vector3(-4.0, 5.0, 3.0)
const DECK_DROP_M: float = 4.4          # rests at y ~0.6, on the bent posts and debris
const DECK_REST_TILT: Vector3 = Vector3(-0.04, 0.07, 0.06)
const FALL_S: float = 0.75
const DEAD_LIGHT_NAMES: PackedStringArray = ["lamp", "neon"]

var stage: int = DamageVfx.Stage.CLEAN
var canopy_tilt_deg: float = 0.0

var _intact: Node3D = null
var _glass: Node3D = null
var _canopy_pivot: Node3D = null
var _sign_pivot: Node3D = null
var _ruin: Node3D = null
var _fallen: Node3D = null
var _fall_t: float = -1.0
var _soot: StandardMaterial3D = null
var _char: StandardMaterial3D = null
var _dark_glass: StandardMaterial3D = null
var _dead_light: StandardMaterial3D = null
var _grey: Array[GPUParticles3D] = []
var _black: Array[GPUParticles3D] = []
var _fire: Array[GPUParticles3D] = []
var _light: OmniLight3D = null
var _ruin_fire_left_s: float = 0.0
var _tilt_target: float = 0.0


func build() -> void:
	_intact = Node3D.new()
	_intact.name = "Intact"
	add_child(_intact)
	_intact.add_child(_piece("gas_station"))
	_glass = _piece("gas_station_glass")
	_intact.add_child(_glass)
	_canopy_pivot = _pivoted("gas_station_canopy", CANOPY_PIVOT)
	_sign_pivot = _pivoted("gas_station_sign", SIGN_PIVOT)
	_ruin = _piece("gas_station_ruin")
	_ruin.visible = false
	add_child(_ruin)
	_fallen = Node3D.new()
	_fallen.name = "FallenDeck"
	_fallen.position = DECK_CENTRE
	_fallen.visible = false
	add_child(_fallen)
	var deck: Node3D = _piece("gas_station_canopy_fallen")
	deck.position = -DECK_CENTRE
	_fallen.add_child(deck)
	_soot = DamageVfxBuilders.damage_overlay(Color(0.06, 0.05, 0.04, 0.55), 0.95, 0.18)
	_char = DamageVfxBuilders.damage_overlay(Color(0.03, 0.025, 0.02, 0.85), 1.0, 0.25)
	_dark_glass = StandardMaterial3D.new()
	_dark_glass.albedo_color = Color(0.015, 0.014, 0.013)
	_dark_glass.roughness = 1.0
	_dead_light = StandardMaterial3D.new()
	_dead_light.albedo_color = Color(0.2, 0.2, 0.19)
	_dead_light.roughness = 0.8
	for at: Vector3 in [ROOF, CANOPY_TOP]:
		_grey.append(_emit("GreySmoke", DamageVfxBuilders.SMOKE_TEX, 4.0, 22, 3.2, DamageVfxBuilders.GREY_SMOKE, 1.4, at))
		_black.append(_emit("BlackSmoke", DamageVfxBuilders.SMOKE_TEX, 5.0, 26, 3.6, DamageVfxBuilders.BLACK_SMOKE, 1.8, at))
	for at: Vector3 in [WINDOW, ROOF + Vector3(-2.0, -0.2, 0.0), CANOPY_TOP + Vector3(1.5, -0.3, 0.0)]:
		_fire.append(_emit("Flames", DamageVfxBuilders.FIRE_TEX, 2.6, 22, 0.9, DamageVfxBuilders.FLAMES, 1.2, at))
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.45, 0.12)
	_light.omni_range = 14.0
	_light.position = Vector3(1.0, 3.0, -1.0)
	_light.visible = false
	add_child(_light)


func apply_stage(next: int) -> void:
	stage = next
	var wrecked: bool = next == DamageVfx.Stage.WRECKED
	_intact.visible = not wrecked
	if wrecked and not _ruin.visible:
		_fall_t = 0.0
		_set_fall(0.0)
	elif not wrecked:
		_fall_t = -1.0
	_ruin.visible = wrecked
	_fallen.visible = wrecked
	_override(_glass, _dark_glass if next >= DamageVfx.Stage.LIGHT else null)
	_dead_lights(_intact, next >= DamageVfx.Stage.LIGHT)
	var overlay: Material = _char if next >= DamageVfx.Stage.BURNING else (_soot if next >= DamageVfx.Stage.SMOKING else null)
	_overlay(_intact, overlay)
	_tilt_target = 7.0 if next >= DamageVfx.Stage.BURNING else (2.0 if next >= DamageVfx.Stage.SMOKING else 0.0)
	if next < DamageVfx.Stage.SMOKING:
		_set_tilt(_tilt_target)
	var ratio: float = DamageVfx.LOW_RATIO if Tuning.get_bool("vfx.low_quality") else 1.0
	for p: GPUParticles3D in _grey + _black + _fire:
		p.amount_ratio = ratio
	_ruin_fire_left_s = RUIN_FIRE_S if wrecked else 0.0
	_set_emitting(_grey, next == DamageVfx.Stage.SMOKING)
	_set_emitting(_black, next == DamageVfx.Stage.BURNING or wrecked)
	_set_emitting(_fire, next == DamageVfx.Stage.BURNING or wrecked)
	_light.visible = next == DamageVfx.Stage.BURNING or wrecked


func smoke_emitting() -> bool:
	return _grey[0].emitting or _black[0].emitting


func fire_emitting() -> bool:
	return _fire[0].emitting


func ruin_visible() -> bool:
	return _ruin.visible


## 0..1 of the deck's fall (1 = resting on the ground).
func deck_fall() -> float:
	return 1.0 if _fall_t < 0.0 else clampf(_fall_t / FALL_S, 0.0, 1.0)


## Deck pose at fall progress `u`: free fall (u^2) to the ground, then a 12 cm bounce.
static func fall_pose(u: float) -> Transform3D:
	var k: float = minf(u / 0.85, 1.0)
	var drop: float = DECK_DROP_M * k * k
	if u > 0.85:
		drop -= 0.12 * sin((u - 0.85) / 0.15 * PI)
	var tilt: Vector3 = DECK_REST_TILT * k
	return Transform3D(Basis.from_euler(tilt), DECK_CENTRE + Vector3.DOWN * drop)


func _set_fall(u: float) -> void:
	_fallen.transform = fall_pose(u)


func _process(delta: float) -> void:
	if _fall_t >= 0.0:
		_fall_t += delta
		_set_fall(deck_fall())
		if _fall_t >= FALL_S:
			_fall_t = -1.0
	if not _light.visible:
		return
	_light.light_energy = 2.2 + 0.9 * sin(RealClock.now_ms() * 0.021) + 0.4 * sin(RealClock.now_ms() * 0.057)
	if canopy_tilt_deg < _tilt_target:
		_set_tilt(minf(_tilt_target, canopy_tilt_deg + delta * 3.0))
	if _ruin_fire_left_s > 0.0:
		_ruin_fire_left_s -= delta
		if _ruin_fire_left_s <= 0.0:  # the ruin keeps smouldering, the flames go out
			_set_emitting(_fire, false)
			_light.visible = false


func _set_tilt(deg: float) -> void:
	canopy_tilt_deg = deg
	_canopy_pivot.rotation = Vector3(deg_to_rad(deg), 0.0, deg_to_rad(deg * 0.3))
	_sign_pivot.rotation = Vector3(0.0, 0.0, deg_to_rad(-deg * 0.6))


func _piece(name_: String) -> Node3D:
	var packed: PackedScene = load(KIT + name_ + ".glb") as PackedScene
	var n: Node3D = packed.instantiate() as Node3D if packed != null else Node3D.new()
	n.name = name_
	return n


func _pivoted(name_: String, pivot: Vector3) -> Node3D:
	var holder := Node3D.new()
	holder.name = name_ + "_pivot"
	holder.position = pivot
	_intact.add_child(holder)
	var piece: Node3D = _piece(name_)
	piece.position = -pivot
	holder.add_child(piece)
	return holder


func _emit(n: String, tex: String, quad_m: float, amount: int, life: float, spec: Dictionary, radius: float,
		at: Vector3) -> GPUParticles3D:
	var s: Dictionary = spec.duplicate(true)
	s["emission_sphere_radius"] = radius
	s["initial_velocity_min"] = float(s["initial_velocity_min"]) * 1.4
	s["initial_velocity_max"] = float(s["initial_velocity_max"]) * 1.6
	var p: GPUParticles3D = DamageVfxBuilders.emitter(self, n, tex, quad_m, amount, life, s, tex == DamageVfxBuilders.FIRE_TEX)
	p.position = at
	p.visibility_aabb = AABB(Vector3(-8, -2, -8), Vector3(16, 24, 16))
	return p


static func _set_emitting(list: Array[GPUParticles3D], on: bool) -> void:
	for p: GPUParticles3D in list:
		p.emitting = on


static func _override(root: Node, mat: Material) -> void:
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).material_override = mat


static func _overlay(root: Node, mat: Material) -> void:
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).material_overlay = mat


## Canopy lights, wall lamps, neon and the vending slot go dark once the station is hit hard.
func _dead_lights(root: Node, dead: bool) -> void:
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.mesh == null:
			continue
		for i: int in mi.mesh.get_surface_count():
			var m: Material = mi.mesh.surface_get_material(i)
			if m != null and DEAD_LIGHT_NAMES.has(m.resource_name):
				mi.set_surface_override_material(i, _dead_light if dead else null)
