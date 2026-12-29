## Camera shake from combat (T-067): every blast shakes by its distance to the followed car
## (`vfx.explosion_trauma` inside `FULL_SHARE` of `vfx.explosion_shake_radius_m`, fading to 0 at its
## edge) and a hit on the local car by its damage (`vfx.hit_trauma`). Child of `ChaseCamera`; reacts
## to `Authority.sim_event` only, so Solo, Host and Guest feel the same.
## Public: `setup(camera, local_slot)`, `set_local_slot(slot)`, static `blast_trauma(dist_m, radius_m, peak)`, `hit_trauma(dmg, peak)`.
class_name CombatShake
extends Node

const FULL_SHARE: float = 0.2
const HEAVY_DMG: float = 30.0
const SMALL_BLAST: float = 0.6
## Props that fall apart without a blast.
const QUIET_PROPS: PackedStringArray = ["guardrail", "lamp_post", "hay_bale"]

var _camera: ChaseCamera = null
var _local_slot: int = -1


func setup(camera: ChaseCamera, local_slot: int = -1) -> void:
	_camera = camera
	_local_slot = local_slot
	Authority.sim_event.connect(_on_sim_event)


func set_local_slot(slot: int) -> void:
	_local_slot = slot


func _exit_tree() -> void:
	if Authority.sim_event.is_connected(_on_sim_event):
		Authority.sim_event.disconnect(_on_sim_event)


static func blast_trauma(dist_m: float, radius_m: float, peak: float) -> float:
	var near: float = radius_m * FULL_SHARE
	return peak * (1.0 - clampf((dist_m - near) / maxf(radius_m - near, 0.001), 0.0, 1.0))


static func hit_trauma(dmg: int, peak: float) -> float:
	return peak * sqrt(clampf(float(dmg) / HEAVY_DMG, 0.0, 1.0))


func _on_sim_event(kind: StringName, data: Dictionary) -> void:
	if _camera == null or _camera.target == null or not is_instance_valid(_camera.target):
		return
	var peak: float = Tuning.get_float("vfx.explosion_trauma")
	match kind:
		&"projectile_exploded":
			if int(data.get("type", 0)) == WeaponRegistry.PROJ_ROCKET:
				peak *= SMALL_BLAST
			_blast(data, peak)
		&"prop_destroyed":
			if not QUIET_PROPS.has(str(data.get("kind", ""))):
				_blast(data, peak)
		&"hit_confirmed":
			var slot: int = _local_slot if _local_slot >= 0 else Authority.local_slot
			if int(data.get("target", -1)) == slot and int(data.get("hp_after", 1)) > 0:
				_camera.raise_trauma(hit_trauma(int(data.get("dmg", 0)), Tuning.get_float("vfx.hit_trauma")))


func _blast(data: Dictionary, peak: float) -> void:
	var dist: float = _camera.target.global_position.distance_to(data.get("pos", Vector3.ZERO) as Vector3)
	_camera.raise_trauma(blast_trauma(dist, Tuning.get_float("vfx.explosion_shake_radius_m"), peak))
