## T-058: bots cross the railway only when no train is near. Two bots fight on Frost Pass while
## trains run as often as the tuning allows; they are (almost) never hit and still cross the track.
extends TestCase

const BATTLE_SCENE: String = "res://ui/battle_scene.tscn"

var _battle: BattleScene = null
var _bot0: BotBrain = null
var _hits: int = 0


func before_each() -> void:
	tick_budget = 30000


func after_each() -> void:
	if _bot0 != null:
		_bot0.teardown()
	_battle.queue_free()
	Tuning.reset_all()
	Tuning.save_now()
	Authority.reset()
	SlowMoDirector.cancel(&"test")


func test_bots_keep_off_the_track_when_a_train_comes() -> void:
	Tuning.set_value("match.countdown_s", 0.1)
	Tuning.set_value("match.round_s", 600.0)
	Tuning.set_value("train.interval_s", 20.0)
	_battle = (load(BATTLE_SCENE) as PackedScene).instantiate() as BattleScene
	_battle.configure(ArenaRegistry.FROST_PASS, VehicleRegistry.BRUISER, VehicleRegistry.VIPER, 58, true)
	add_child(_battle)
	_bot0 = BotBrain.new()
	_bot0.setup(0, _battle.get_car(1), _battle.combat, ArenaBuilder.waypoints(_battle.arena.get("layout") as Dictionary),
			BotBrain.Difficulty.NORMAL, 58)
	_battle.set_car_driver(0, _bot0)
	var train: Train = (_battle.arena as FrostPass).train
	train.car_hit.connect(func(car: ChassisPhysics) -> void:
		_hits += 1
		print("[T-058] bot hit at %s, forward %.1f m/s" % [car.global_position, car.forward_speed()]))
	var crossings: int = 0
	var side: PackedFloat32Array = [1.0, -1.0]
	for _t: int in 60 * 130:
		await await_physics_frames(1)
		for slot: int in 2:
			_battle.combat.hulls[slot].set_hp(_battle.combat.hulls[slot].max_hp)
			var z: float = _battle.get_car(slot).global_position.z
			if absf(z) > 5.0 and signf(z) != side[slot]:
				side[slot] = signf(z)
				crossings += 1
	print("[T-058] %d passes, %d crossings, %d hits" % [train.schedule.pass_index + 1, crossings, _hits])
	assert_true(crossings >= 6, "the bots still cross the track (%d)" % crossings)
	assert_true(_hits <= 1, "bots hit by the train: %d" % _hits)
