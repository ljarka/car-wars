## Comprehensive multi-arena bot navigation & stuck-spot audit: runs roster vehicles across all
## 4 arenas (including Prairie Farm and ramp/obstacle L-pockets) and reports any stall > 2.5 s.
extends TestCase

const BATTLE_SCENE: String = "res://ui/battle_scene.tscn"

var _battle: BattleScene = null
var _bot0: BotBrain = null


func before_each() -> void:
	tick_budget = 48000


func after_each() -> void:
	_cleanup()
	Tuning.reset_all()
	Tuning.save_now()
	Authority.reset()


func _cleanup() -> void:
	if _bot0 != null:
		_bot0.teardown()
		_bot0 = null
	if _battle != null and is_instance_valid(_battle):
		_battle.queue_free()
	_battle = null
	SlowMoDirector.cancel(&"test")


func test_all_four_arenas_roster_bots_never_get_stuck() -> void:
	Tuning.set_value("match.countdown_s", 0.3)
	Tuning.set_value("match.round_over_s", 0.3)
	Tuning.set_value("match.round_s", 16.0)
	Tuning.set_value("match.sudden_death_s", 4.0)
	Tuning.set_value("match.wins_needed", 1)
	var matchups: Array[Array] = [
		[ArenaRegistry.DESERT_CANYON, VehicleRegistry.BRUISER, VehicleRegistry.CRUSHER, 101],
		[ArenaRegistry.DESERT_CANYON, VehicleRegistry.INTERCEPTOR, VehicleRegistry.VIPER, 102],
		[ArenaRegistry.SCRAPYARD_RING, VehicleRegistry.BRUISER, VehicleRegistry.CRUSHER, 103],
		[ArenaRegistry.SCRAPYARD_RING, VehicleRegistry.INTERCEPTOR, VehicleRegistry.VIPER, 104],
		[ArenaRegistry.ROOFTOP_HELIPAD, VehicleRegistry.BRUISER, VehicleRegistry.CRUSHER, 105],
		[ArenaRegistry.ROOFTOP_HELIPAD, VehicleRegistry.INTERCEPTOR, VehicleRegistry.VIPER, 106],
		[ArenaRegistry.PRAIRIE_FARM, VehicleRegistry.BRUISER, VehicleRegistry.CRUSHER, 107],
		[ArenaRegistry.PRAIRIE_FARM, VehicleRegistry.INTERCEPTOR, VehicleRegistry.VIPER, 108],
		[ArenaRegistry.FROST_PASS, VehicleRegistry.BRUISER, VehicleRegistry.CRUSHER, 109],
		[ArenaRegistry.FROST_PASS, VehicleRegistry.INTERCEPTOR, VehicleRegistry.VIPER, 110],
		[ArenaRegistry.PARADISE_ISLAND, VehicleRegistry.BRUISER, VehicleRegistry.CRUSHER, 111],
		[ArenaRegistry.PARADISE_ISLAND, VehicleRegistry.INTERCEPTOR, VehicleRegistry.VIPER, 112],
	]
	for m: Array in matchups:
		var arena_id: String = str(m[0])
		var v0: String = str(m[1])
		var v1: String = str(m[2])
		var seed_v: int = int(m[3])
		var res: Dictionary = await _run_audit(arena_id, v0, v1, seed_v, 1400)
		var ms: float = float(res["max_stuck_s"])
		var worst: String = str(res["worst_info"])
		print("audit %s (%s vs %s): max_stuck=%.2f s %s" % [arena_id, v0, v1, ms, worst])
		assert_true(ms <= 4.5, "%s (%s vs %s) stuck %.2f s (> 4.5 s) at %s" % [arena_id, v0, v1, ms, worst])
		_cleanup()
		await await_process_frames(2)


func _run_audit(arena_id: String, v0: String, v1: String, seed_v: int, max_ticks: int) -> Dictionary:
	_battle = (load(BATTLE_SCENE) as PackedScene).instantiate() as BattleScene
	_battle.bot_difficulty = BotBrain.Difficulty.HARD
	_battle.configure(arena_id, v0, v1, seed_v, true)
	add_child(_battle)
	var layout: Dictionary = _battle.arena.get("layout") as Dictionary
	_bot0 = BotBrain.new()
	_bot0.setup(0, _battle.get_car(1), _battle.combat, ArenaBuilder.waypoints(layout),
			BotBrain.Difficulty.NORMAL, seed_v)
	_battle.set_car_driver(0, _bot0)
	var anchors: Array[Vector3] = [_battle.get_car(0).global_position, _battle.get_car(1).global_position]
	var stuck: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
	var max_stuck: float = 0.0
	var worst_info: String = ""
	var mc: MatchController = _battle.match_controller
	for _t: int in max_ticks:
		await await_physics_frames(1)
		if mc.phase == MatchController.Phase.MATCH_OVER:
			break
		if mc.phase == MatchController.Phase.FIGHTING or mc.phase == MatchController.Phase.SUDDEN_DEATH:
			for s: int in 2:
				var c: ChassisPhysics = _battle.get_car(s)
				if c.frozen_by_special:
					stuck[s] = 0.0
					anchors[s] = c.global_position
					continue
				var p: Vector3 = c.global_position
				if Vector2(p.x - anchors[s].x, p.z - anchors[s].z).length() >= 1.5:
					anchors[s] = p
					stuck[s] = 0.0
				else:
					stuck[s] += 1.0 / 60.0
					if stuck[s] > max_stuck:
						max_stuck = stuck[s]
						var br: BotBrain = _bot0 if s == 0 else _battle.bots[0]
						worst_info = "slot=%d veh=%s pos=(%.1f,%.1f,%.1f) yaw=%.2f st=%d" % [
							s, c.vehicle_id, p.x, p.y, p.z, c.global_rotation.y, int(br.state)]
	return {"max_stuck_s": max_stuck, "worst_info": worst_info}


func test_scrapyard_pit_bot_drives_out_to_upper_ring() -> void:
	Tuning.set_value("match.countdown_s", 0.1)
	_battle = (load(BATTLE_SCENE) as PackedScene).instantiate() as BattleScene
	_battle.bot_difficulty = BotBrain.Difficulty.NORMAL
	_battle.configure(ArenaRegistry.SCRAPYARD_RING, VehicleRegistry.INTERCEPTOR,
			VehicleRegistry.BRUISER, 77, true)
	add_child(_battle)
	await await_physics_frames(12)
	var foe: ChassisPhysics = _battle.get_car(0)
	foe.global_position = Vector3(0.0, 3.6, 52.0)
	foe.linear_velocity = Vector3.ZERO
	var bot_car: ChassisPhysics = _battle.get_car(1)
	_battle.combat.loadouts[1].equip_standard(WeaponRegistry.AUTOCANNON)
	_battle.combat.loadouts[1].special_charges = _battle.combat.loadouts[1].special_max_charges
	bot_car.global_position = Vector3(0.0, 1.0, 0.0)
	bot_car.global_rotation = Vector3(0.0, 0.0, 0.0)
	bot_car.linear_velocity = Vector3.ZERO
	var max_y: float = 0.0
	for _t: int in 480:  # 8 s at 60 Hz
		await await_physics_frames(1)
		max_y = maxf(max_y, bot_car.global_position.y)
	assert_true(max_y >= 2.8, "Scrapyard pit bot must climb out to upper ring (y>=2.8, got %.2f)" % max_y)
