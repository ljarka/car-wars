## Ordnance presentation (T-011, ADR 0015): listens to `sim_event` only, so Solo, Host and Guest
## look the same. `weapon_fired` of `wpn:sky_mortar` -> `MortarWarningRing` on `target_pos`
## (shown `sky_mortar_warning_s` before impact); `projectile_exploded` -> `Explosion` (a Guest gets
## it at the interpolation playhead, never before the shell arrives) and clears that shell's ring.
## Public: `setup(authority := null)`, `teardown()`, `ring_node(proj_id) -> MortarWarningRing`,
## `explosions_presented`, signal `explosion_presented(proj_id, type, pos)`.
class_name OrdnanceFx
extends Node3D

signal explosion_presented(proj_id: int, type: int, pos: Vector3)

const SMALL_BLAST_SCALE: float = 0.55

var explosions_presented: int = 0

var _rings: Dictionary = {}  # proj_id -> MortarWarningRing
var _auth: Node = null


func setup(authority: Node = null) -> void:
	teardown()
	_auth = authority if authority != null else Authority
	_auth.sim_event.connect(_on_sim_event)


func teardown() -> void:
	if _auth != null and is_instance_valid(_auth) and _auth.sim_event.is_connected(_on_sim_event):
		_auth.sim_event.disconnect(_on_sim_event)
	_auth = null
	for ring: Variant in _rings.values():
		if is_instance_valid(ring):
			(ring as Node).queue_free()
	_rings.clear()


func _exit_tree() -> void:
	teardown()


func ring_node(proj_id: int) -> MortarWarningRing:
	var r: Variant = _rings.get(proj_id, null)
	return r as MortarWarningRing if is_instance_valid(r) else null


func _on_sim_event(kind: StringName, data: Dictionary) -> void:
	if kind == &"weapon_fired" and int(data.get("weapon_id", 0)) == WeaponRegistry.SKY_MORTAR:
		_spawn_ring(int(data["proj_id"]), data["target_pos"] as Vector3)
	elif kind == &"projectile_exploded":
		_present_blast(int(data["proj_id"]), int(data["type"]), data["pos"] as Vector3)


func _spawn_ring(proj_id: int, pos: Vector3) -> void:
	var flight: float = Tuning.get_float("weapons.sky_mortar_flight_s")
	var ring: MortarWarningRing = (load(MortarWarningRing.SCENE) as PackedScene).instantiate() \
			as MortarWarningRing
	add_child(ring)
	ring.global_position = pos
	ring.setup(flight - Tuning.get_float("weapons.sky_mortar_warning_s"), flight,
			Tuning.get_float("weapons.sky_mortar_blast_radius_m"))
	_rings[proj_id] = ring


func _present_blast(proj_id: int, type: int, pos: Vector3) -> void:
	var ring: MortarWarningRing = ring_node(proj_id)
	if ring != null:
		ring.finish()
	_rings.erase(proj_id)
	var boom: Node3D = (load(Explosion.SCENE) as PackedScene).instantiate() as Node3D
	add_child(boom)
	boom.global_position = pos
	if type == WeaponRegistry.PROJ_ROCKET:
		boom.scale = Vector3.ONE * SMALL_BLAST_SCALE
	boom.call("play")
	explosions_presented += 1
	explosion_presented.emit(proj_id, type, pos)
