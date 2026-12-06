## Tactical combat & evasion helpers for `BotBrain` (split out to stay under the 300-line cap):
## target lead prediction, barrel-trap targeting, per-weapon & per-vehicle Special logic,
## close-range anti-joust spacing, and smart perpendicular missile/mortar evasion.
## Public (static): `lead_target`, `barrel_trap_target`, `should_fire`, `want_cycle_weapon`,
## `should_use_special`, `combat_steer_point`, `best_evade_target`.
class_name BotTactics
extends RefCounted

const BARREL_TRAP_RADIUS_M: float = 6.2
const BARREL_SELF_SAFE_M: float = 7.5
const ATTACK_RANGE_M: float = 44.0
const FIRE_CONE_DEG: float = 18.0


## Predicts where `foe` will be when our shot lands (0 lead on Easy, partial on Normal, full on Hard).
static func lead_target(car: ChassisPhysics, foe: ChassisPhysics, weapon_id: int, diff: int) -> Vector3:
	if diff == BotBrain.Difficulty.EASY or foe == null or not is_instance_valid(foe):
		return foe.global_position if foe != null else Vector3.ZERO
	var dist: float = car.global_position.distance_to(foe.global_position)
	var lead_s: float = 0.0
	if weapon_id == WeaponRegistry.SKY_MORTAR:
		lead_s = minf(0.85, Tuning.get_float("weapons.sky_mortar_flight_s") * 0.6)
	elif weapon_id == WeaponRegistry.HOMING_MISSILE or weapon_id == WeaponRegistry.ROCKET_SALVO:
		lead_s = minf(0.65, dist / 38.0)
	else:
		lead_s = minf(0.18, dist / 160.0)
	var scale: float = 0.95 if diff == BotBrain.Difficulty.HARD else 0.55
	var flat_vel: Vector3 = Vector3(foe.linear_velocity.x, 0.0, foe.linear_velocity.z)
	return foe.global_position + flat_vel * (lead_s * scale)


## Returns an intact explosive barrel/pump position near `foe` (safe from `car`) if shootable.
static func barrel_trap_target(car: ChassisPhysics, foe: ChassisPhysics, combat: CombatRig, diff: int) -> Vector3:
	if diff == BotBrain.Difficulty.EASY or combat == null or foe == null:
		return Vector3.INF
	var best: Vector3 = Vector3.INF
	var best_d: float = BARREL_TRAP_RADIUS_M
	for p: Node in combat.props:
		if not (p is DestructibleProp):
			continue
		var prop: DestructibleProp = p as DestructibleProp
		if prop.destroyed or prop.is_presented_destroyed():
			continue
		var ppos: Vector3 = prop.global_position
		var d_foe: float = ppos.distance_to(foe.global_position)
		if d_foe > best_d or ppos.distance_to(car.global_position) < BARREL_SELF_SAFE_M:
			continue
		if ppos.distance_to(car.global_position) <= ATTACK_RANGE_M and _clear_shot(car, ppos + Vector3.UP * 0.7):
			best_d = d_foe
			best = ppos + Vector3.UP * 0.5
	return best


## Per-weapon fire gate: mines drop when chased, mortars lob over cover, missiles use wider lock cone.
static func should_fire(lo: WeaponLoadout, diff: int, dist: float, los: bool, ang_deg: float) -> bool:
	var wid: int = lo.standard_id if lo != null else WeaponRegistry.DEFAULT_WEAPON
	if wid == WeaponRegistry.MINE:
		return diff != BotBrain.Difficulty.EASY and dist <= 16.0 and absf(ang_deg) >= 115.0
	if wid == WeaponRegistry.SKY_MORTAR and diff != BotBrain.Difficulty.EASY:
		return dist >= 12.0 and dist <= 52.0 and absf(ang_deg) <= 35.0
	if not los:
		return false
	if wid == WeaponRegistry.HOMING_MISSILE and diff != BotBrain.Difficulty.EASY:
		return dist <= 54.0 and absf(ang_deg) <= 40.0
	return dist <= ATTACK_RANGE_M and absf(ang_deg) <= FIRE_CONE_DEG


## Cycles away from Mines when facing the foe, or onto a carried weapon when only MG is active.
static func want_cycle_weapon(lo: WeaponLoadout, diff: int, dist: float, ang_deg: float) -> bool:
	if diff == BotBrain.Difficulty.EASY or lo == null or lo.inventory.is_empty():
		return false
	var wid: int = lo.standard_id
	if wid == WeaponRegistry.MINE and absf(ang_deg) < 95.0:
		return true
	if lo.active_index < 0:
		for item: Dictionary in lo.inventory:
			var id: int = int(item.get("id", 0))
			if id != WeaponRegistry.MINE or (dist <= 16.0 and absf(ang_deg) >= 115.0):
				return true
	return false


## Per-vehicle Special firing gate so Crusher doesn't whiff at 18m and Bruiser/Viper shine at their range.
static func should_use_special(car: ChassisPhysics, lo: WeaponLoadout, diff: int,
		dist: float, los: bool, ang_deg: float) -> bool:
	if lo == null or lo.special_charges <= 0:
		return false
	if diff == BotBrain.Difficulty.EASY:
		return los and dist <= 24.0
	var sp_id: String = VehicleRegistry.special_id(car.vehicle_id)
	match sp_id:
		"spc:compactor":
			return los and dist <= 7.5 and absf(ang_deg) <= 28.0
		"spc:bass_quake":
			return dist <= 13.5
		"spc:swarm_storm":
			return dist >= 12.0 and dist <= 48.0
		_:
			var cone: float = 12.0 if diff == BotBrain.Difficulty.HARD else 18.0
			return los and dist <= 32.0 and absf(ang_deg) <= cone


## Prevents nose-to-nose jousting stalls at close range (unless Crusher is lining up Compactor).
static func combat_steer_point(car: ChassisPhysics, foe: ChassisPhysics, aim_pt: Vector3,
		lo: WeaponLoadout, diff: int, dist: float) -> Vector3:
	if diff == BotBrain.Difficulty.EASY or dist >= 11.5:
		return aim_pt
	if lo != null and lo.special_charges > 0 and VehicleRegistry.special_id(car.vehicle_id) == "spc:compactor":
		return aim_pt  # Crusher wants point-blank contact for Compactor
	var side: Vector3 = car.global_basis.x
	side.y = 0.0
	side = side.normalized() if side.length_squared() > 0.01 else Vector3.RIGHT
	var right_pt: Vector3 = foe.global_position + side * 8.0
	var left_pt: Vector3 = foe.global_position - side * 8.0
	return right_pt if BotPerception.clear_drive(car, right_pt) else left_pt


## Picks the clearest perpendicular dodge direction (never blindly steering into a wall).
static func best_evade_target(car: ChassisPhysics, mortar_pos: Vector3) -> Vector3:
	if mortar_pos != Vector3.INF:
		var away: Vector3 = car.global_position - mortar_pos
		away.y = 0.0
		if away.length_squared() > 0.1:
			return car.global_position + away.normalized() * 15.0
	var right_dir: Vector3 = car.global_basis.x
	right_dir.y = 0.0
	right_dir = right_dir.normalized() if right_dir.length_squared() > 0.01 else Vector3.RIGHT
	var right_pt: Vector3 = car.global_position + right_dir * 14.0
	var left_pt: Vector3 = car.global_position - right_dir * 14.0
	if BotPerception.clear_drive(car, right_pt):
		return right_pt
	if BotPerception.clear_drive(car, left_pt):
		return left_pt
	return right_pt


static func _clear_shot(car: ChassisPhysics, target: Vector3) -> bool:
	var space: PhysicsDirectSpaceState3D = car.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(
		car.global_position + Vector3.UP * 0.5, target, 1, [car.get_rid()])
	return space.intersect_ray(q).is_empty()
