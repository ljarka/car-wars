## Solo AI bot brain (T-018, specs/game-design.md §9): drives through the human `PlayerInput`
## contract (`next_input(car, sim_delta)`), navigating the arena `WaypointPath` across states
## `SEEK_PICKUP / CHASE / ATTACK / EVADE / RECOVER`. Reaction delay & stuck timers run on
## `SimClock`; aim noise comes from a seeded `RandomNumberGenerator`.
## Public: `Difficulty`, `State`, `difficulty`, `state`, `slot`, `active`, `steering`,
## `setup(slot, foe_car, combat, path, difficulty, seed, authority)`, `teardown()`,
## `next_input(car, sim_delta) -> PlayerInput`.
class_name BotBrain
extends RefCounted

enum Difficulty { EASY, NORMAL, HARD }
enum State { SEEK_PICKUP, CHASE, ATTACK, EVADE, RECOVER }

const DIFF_KEYS: PackedStringArray = ["easy", "normal", "hard"]
const ATTACK_RANGE_M: float = 42.0
const RECOVER_DUR_S: float = 0.9
const STUCK_DIST_M: float = 1.2
const FIRE_CONE_DEG: float = 18.0

var difficulty: Difficulty = Difficulty.NORMAL
var state: State = State.CHASE
var slot: int = 1
var active: bool = true
var steering: BotSteering = BotSteering.new()
var nav_map: ArenaNavMap = ArenaNavMap.new()
var _nav_built: bool = false

var _foe: ChassisPhysics = null
var _combat: CombatRig = null
var _auth: Node = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _mortar_rings: Array[Dictionary] = []
var _react_left_s: float = 0.0
var _stuck_s: float = 0.0
var _stuck_anchor: Vector3 = Vector3.ZERO
var _recover_left_s: float = 0.0
var _goal_pos: Vector3 = Vector3.ZERO
var _aim_offset_deg: float = 0.0
var _want_fire: bool = false
var _want_boost: bool = false
var _want_special: bool = false
var _want_cycle: bool = false
var _evade_target: Vector3 = Vector3.ZERO
var _flank_left_s: float = 0.0
var _flank_target: Vector3 = Vector3.ZERO


func setup(p_slot: int, foe_car: ChassisPhysics, combat: CombatRig, wp_path: WaypointPath,
		p_difficulty: Difficulty = Difficulty.NORMAL, seed_val: int = 1,
		authority: Node = null) -> void:
	teardown()
	slot = p_slot
	_foe = foe_car
	_combat = combat
	difficulty = p_difficulty
	_rng.seed = seed_val + p_slot * 997
	steering.set_path(wp_path)
	_auth = authority if authority != null else Authority
	if _auth != null and not _auth.sim_event.is_connected(_on_sim_event):
		_auth.sim_event.connect(_on_sim_event)
	_stuck_s = 0.0
	_recover_left_s = 0.0
	_flank_left_s = 0.0
	_react_left_s = 0.0
	_nav_built = false
	_mortar_rings.clear()


func teardown() -> void:
	if _auth != null and is_instance_valid(_auth) and _auth.sim_event.is_connected(_on_sim_event):
		_auth.sim_event.disconnect(_on_sim_event)
	_auth = null
	_mortar_rings.clear()


func next_input(car: ChassisPhysics, sim_delta: float) -> PlayerInput:
	if not active or car == null or not is_instance_valid(car):
		return PlayerInput.new()
	if not _nav_built:
		nav_map.build_for_path(car, steering.path)
		_nav_built = true
	_decay_mortars(sim_delta)
	_update_stuck(car, sim_delta)
	if _flank_left_s > 0.0:
		_flank_left_s = maxf(0.0, _flank_left_s - sim_delta)
	_react_left_s -= sim_delta
	if _react_left_s <= 0.0:
		_react_left_s = _param("reaction_s")
		_decide(car)
	var lo: WeaponLoadout = _combat.loadouts[slot] if (_combat != null and slot < _combat.loadouts.size()) else null
	var target: Vector3 = _goal_pos
	if _flank_left_s > 0.0 and state != State.RECOVER:
		target = _steer_target(car, _flank_target, 11.0)
	elif state == State.EVADE:
		target = nav_map.next_steer_point(car.global_position, _evade_target, 9.0) if nav_map.is_ready() else _evade_target
	elif state != State.ATTACK or absf(car.global_position.y - _goal_pos.y) > WaypointPath.SAME_LEVEL_Y_M:
		# Chase/pickups stay on the hand-placed waypoint graph: grid routing lost ~70% of
		# Hard-vs-Easy matches when only one side used it (lanes away from the foe's line).
		if BotPerception.clear_drive(car, _goal_pos):
			target = _goal_pos  # open ground: drive straight, props sweep dodges barrels
		else:
			steering.set_goal(car.global_position, _goal_pos)
			target = steering.next_waypoint(car.global_position, _goal_pos, -car.global_basis.z)
	else:
		var aim_pt: Vector3 = _aimed_point(car, _goal_pos)
		var fdist: float = car.global_position.distance_to(_foe.global_position) if _foe != null and is_instance_valid(_foe) else 99.0
		target = BotTactics.combat_steer_point(car, _foe, aim_pt, lo, int(difficulty), fdist)
	if state != State.RECOVER and difficulty != Difficulty.EASY and _foe != null and is_instance_valid(_foe):
		var fdist2: float = car.global_position.distance_to(_foe.global_position)
		var flos: bool = BotPerception.has_los(car, _foe)
		var wid: int = lo.standard_id if lo != null else WeaponRegistry.DEFAULT_WEAPON
		var lead_pt: Vector3 = _aimed_point(car, BotTactics.lead_target(car, _foe, wid, int(difficulty)))
		if BotTactics.should_fire(lo, int(difficulty), fdist2, flos, _angle_to_deg(car, lead_pt)):
			_want_fire = true
			_flank_left_s = 0.0
	var edge: bool = BotPerception.near_drop_edge(car)
	var wall_avoid: Dictionary = BotPerception.wall_avoidance(car)
	var inp: PlayerInput = steering.build_input(
			car, target, _param("top_speed_scale"), state == State.RECOVER,
			_want_boost, _want_fire, _want_special, _want_cycle, edge, wall_avoid, sim_delta)
	if steering.orbit_detected and _flank_left_s <= 0.0:
		_pick_flank_breakout(car)
	_want_boost = false
	_want_special = false
	_want_cycle = false
	return inp


func _decide(car: ChassisPhysics) -> void:
	_want_fire = false
	_want_boost = false
	_want_special = false
	_want_cycle = false
	if _recover_left_s > 0.0:
		state = State.RECOVER
		return
	var noise: float = _param("aim_noise_deg")
	_aim_offset_deg = _rng.randf_range(-noise, noise)
	# 1. Evade incoming missile lock or Sky Mortar ring.
	var locked: bool = BotPerception.is_missile_locked(_combat, slot)
	var mortar_pos: Vector3 = BotPerception.active_mortar_threat(car, _mortar_rings)
	if (locked or mortar_pos != Vector3.INF) and _rng.randf() < _param("dodge_chance"):
		state = State.EVADE
		_evade_target = BotTactics.best_evade_target(car, mortar_pos)
		_want_boost = true
		return
	# 2. Pickups: low HP -> Repair Kit; Golden Crate; or weapon crate when only MG carried.
	var hull: DamageHull = _combat.hulls[slot] if (_combat != null and slot < _combat.hulls.size()) else null
	var lo: WeaponLoadout = _combat.loadouts[slot] if (_combat != null and slot < _combat.loadouts.size()) else null
	if hull != null and float(hull.hp) / maxf(float(hull.max_hp), 1.0) < Tuning.get_float("bot.repair_hp_ratio"):
		var rep: PickupPad = BotPerception.nearest_pickup(car, _combat, "repair")
		if rep != null:
			state = State.SEEK_PICKUP
			_goal_pos = rep.global_position
			_want_boost = difficulty != Difficulty.EASY and car.global_position.distance_to(_goal_pos) > 16.0
			return
	if lo != null and lo.special_charges < lo.special_max_charges and difficulty != Difficulty.EASY:
		var gold: PickupPad = BotPerception.nearest_pickup(car, _combat, "special")
		if gold != null:
			state = State.SEEK_PICKUP
			_goal_pos = gold.global_position
			_want_boost = difficulty == Difficulty.HARD and car.global_position.distance_to(_goal_pos) > 14.0
			return
	if lo != null and lo.inventory.is_empty():
		var crate: PickupPad = BotPerception.nearest_pickup(car, _combat, "crate")
		if crate != null and car.global_position.distance_to(crate.global_position) < 28.0:
			state = State.SEEK_PICKUP
			_goal_pos = crate.global_position
			return
	# 3. Combat vs Chase.
	if _foe == null or not is_instance_valid(_foe):
		state = State.CHASE
		_goal_pos = Vector3.ZERO
		return
	var dist: float = car.global_position.distance_to(_foe.global_position)
	var los: bool = BotPerception.has_los(car, _foe)
	var wid: int = lo.standard_id if lo != null else WeaponRegistry.DEFAULT_WEAPON
	var trap_pt: Vector3 = BotTactics.barrel_trap_target(car, _foe, _combat, int(difficulty))
	var aim_raw: Vector3 = trap_pt if trap_pt != Vector3.INF else BotTactics.lead_target(car, _foe, wid, int(difficulty))
	var ang_deg: float = _angle_to_deg(car, _aimed_point(car, aim_raw))
	if BotTactics.want_cycle_weapon(lo, int(difficulty), dist, ang_deg):
		_want_cycle = true
	_goal_pos = aim_raw
	if (dist <= ATTACK_RANGE_M and los) or trap_pt != Vector3.INF:
		state = State.ATTACK
		_want_fire = BotTactics.should_fire(lo, int(difficulty), dist, los or trap_pt != Vector3.INF, ang_deg)
		if BotTactics.should_use_special(car, lo, int(difficulty), dist, los, ang_deg) \
				and _rng.randf() < _param("special_chance"):
			_want_special = true
		if difficulty == Difficulty.HARD and dist > 20.0 and absf(ang_deg) < 12.0:
			_want_boost = true
	else:
		state = State.CHASE
		_want_fire = BotTactics.should_fire(lo, int(difficulty), dist, los, ang_deg)
		if BotTactics.should_use_special(car, lo, int(difficulty), dist, los, ang_deg) \
				and _rng.randf() < _param("special_chance"):
			_want_special = true
		if difficulty != Difficulty.EASY and dist > 26.0 and _rng.randf() < 0.25:
			_want_boost = true


func _update_stuck(car: ChassisPhysics, sim_delta: float) -> void:
	if _recover_left_s > 0.0:
		_recover_left_s = maxf(0.0, _recover_left_s - sim_delta)
		if _recover_left_s <= 0.0:
			_stuck_s = 0.0
			_stuck_anchor = car.global_position
			steering.invalidate_route()
		return
	if car.frozen_by_special:
		_stuck_s = 0.0
		_stuck_anchor = car.global_position
		return
	if _stuck_anchor == Vector3.ZERO:
		_stuck_anchor = car.global_position
	var moved: float = Vector2(car.global_position.x - _stuck_anchor.x,
			car.global_position.z - _stuck_anchor.z).length()
	if moved >= STUCK_DIST_M:
		_stuck_anchor = car.global_position
		_stuck_s = 0.0
	else:
		var rate: float = 2.0 if absf(car.forward_speed()) < 0.8 else 1.0
		_stuck_s += sim_delta * rate
		if _stuck_s >= Tuning.get_float("bot.stuck_s"):
			_recover_left_s = RECOVER_DUR_S
			steering.flip_recover_dir()
			state = State.RECOVER


func _aimed_point(car: ChassisPhysics, raw_target: Vector3) -> Vector3:
	var offset: Vector3 = raw_target - car.global_position
	return car.global_position + offset.rotated(Vector3.UP, deg_to_rad(_aim_offset_deg))


func _angle_to_deg(car: ChassisPhysics, pt: Vector3) -> float:
	var to_t: Vector3 = pt - car.global_position
	to_t.y = 0.0
	var fwd: Vector3 = -car.global_basis.z
	fwd.y = 0.0
	if to_t.length_squared() < 0.01 or fwd.length_squared() < 0.001:
		return 0.0
	return rad_to_deg(atan2(-fwd.normalized().cross(to_t.normalized()).y, fwd.normalized().dot(to_t.normalized())))


func _param(suffix: String) -> float:
	return Tuning.get_float("bot.%s.%s" % [DIFF_KEYS[int(difficulty)], suffix])


func _on_sim_event(kind: StringName, data: Dictionary) -> void:
	if kind == &"weapon_fired" and int(data.get("weapon_id", 0)) == WeaponRegistry.SKY_MORTAR \
			and int(data.get("player_slot", -1)) != slot:
		_mortar_rings.append({
			"pos": data.get("target_pos", Vector3.ZERO) as Vector3,
			"left": Tuning.get_float("weapons.sky_mortar_flight_s"),
		})
	elif kind == &"round_start":
		_mortar_rings.clear()
		_stuck_s = 0.0
		_recover_left_s = 0.0


func _decay_mortars(sim_delta: float) -> void:
	var i: int = _mortar_rings.size() - 1
	while i >= 0:
		var left: float = float(_mortar_rings[i]["left"]) - sim_delta
		if left <= 0.0:
			_mortar_rings.remove_at(i)
		else:
			_mortar_rings[i]["left"] = left
		i -= 1


## Breaks an endless orbit by pulling out toward a random open arena point for ~1.4 s.
func _pick_flank_breakout(car: ChassisPhysics) -> void:
	_flank_left_s = _rng.randf_range(1.1, 1.6)
	if nav_map.is_ready():
		_flank_target = nav_map.random_open_point(_rng, car.global_position)
		return
	if steering.path != null and not steering.path.nodes.is_empty():
		var best: Array[Vector3] = []
		for v: Variant in steering.path.nodes.values():
			var p: Vector3 = v as Vector3
			var d: float = car.global_position.distance_to(p)
			if d >= 16.0 and d <= 42.0:
				best.append(p)
		if not best.is_empty():
			_flank_target = best[_rng.randi_range(0, best.size() - 1)]
			return
	var ang: float = _rng.randf_range(0.0, TAU)
	_flank_target = car.global_position + Vector3(cos(ang), 0.0, sin(ang)) * 22.0


func _steer_target(car: ChassisPhysics, goal: Vector3, lookahead: float) -> Vector3:
	if nav_map.is_ready() and absf(car.global_position.y - goal.y) < 1.6:
		return nav_map.next_steer_point(car.global_position, goal, lookahead)
	steering.set_goal(car.global_position, goal)
	return steering.next_waypoint(car.global_position, goal)

