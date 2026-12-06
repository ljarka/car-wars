## Unit tests for `BotTactics`: lead prediction, per-weapon fire/cycle rules (Mine rear drop,
## Mortar over-cover lob, Homing wider cone), and per-vehicle Special distance/cone gates.
extends TestCase


func test_weapon_fire_and_cycle_rules() -> void:
	var lo := WeaponLoadout.new()
	lo.inventory = [{"id": WeaponRegistry.MINE, "ammo": 2}]
	lo.active_index = 0
	lo.standard_id = WeaponRegistry.MINE
	assert_false(BotTactics.should_fire(lo, BotBrain.Difficulty.HARD, 10.0, true, 5.0),
		"never drops mine when facing foe")
	assert_true(BotTactics.want_cycle_weapon(lo, BotBrain.Difficulty.HARD, 10.0, 5.0),
		"cycles away from mine when facing foe")
	assert_true(BotTactics.should_fire(lo, BotBrain.Difficulty.HARD, 12.0, true, 160.0),
		"drops mine when foe chases from behind")

	lo.standard_id = WeaponRegistry.SKY_MORTAR
	assert_true(BotTactics.should_fire(lo, BotBrain.Difficulty.NORMAL, 28.0, false, 15.0),
		"Sky Mortar fires over cover without direct LOS")
	lo.standard_id = WeaponRegistry.HOMING_MISSILE
	assert_true(BotTactics.should_fire(lo, BotBrain.Difficulty.HARD, 40.0, true, 34.0),
		"Homing Missile uses wider lock-on cone")
	lo.free()


func test_per_vehicle_special_gates() -> void:
	var lo := WeaponLoadout.new()
	lo.special_charges = 1
	var car := ChassisPhysics.new()
	car.vehicle_id = VehicleRegistry.CRUSHER
	assert_false(BotTactics.should_use_special(car, lo, BotBrain.Difficulty.HARD, 15.0, true, 0.0),
		"Crusher holds Compactor beyond grab range")
	assert_true(BotTactics.should_use_special(car, lo, BotBrain.Difficulty.HARD, 6.0, true, 10.0),
		"Crusher fires Compactor at close range")
	car.vehicle_id = VehicleRegistry.BRUISER
	assert_true(BotTactics.should_use_special(car, lo, BotBrain.Difficulty.HARD, 11.0, false, 150.0),
		"Bruiser fires 360-deg Bass Quake without nose-on aim")
	car.vehicle_id = VehicleRegistry.VIPER
	assert_false(BotTactics.should_use_special(car, lo, BotBrain.Difficulty.HARD, 6.0, true, 0.0),
		"Viper skips Swarm Storm at point-blank")
	assert_true(BotTactics.should_use_special(car, lo, BotBrain.Difficulty.HARD, 30.0, false, 90.0),
		"Viper launches Swarm Storm at mid/long range")
	car.free()
	lo.free()
