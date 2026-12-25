## T-059: on every arena four big cars start side by side on the two arena spawns with free ground
## under all wheels: after settling nobody is stuck in a prop, pushed away, tipped over or damaged.
extends TestCase

const CARS: PackedStringArray = ["crusher", "bruiser", "crusher", "bruiser"]


func after_each() -> void:
	Authority.reset()


func test_four_cars_fit_on_every_arena() -> void:
	tick_budget = 6000
	for id: String in ArenaRegistry.ids():
		var battle: BattleScene = (load("res://ui/battle_scene.tscn") as PackedScene).instantiate() as BattleScene
		battle.configure(id, CARS[0], CARS[1], 1, false)
		battle.bot_vehicles = CARS.slice(2)
		add_child(battle)
		await await_physics_frames(90)
		for slot: int in 4:
			var car: ChassisPhysics = battle.get_car(slot)
			var from: Vector3 = battle.spawn_points[slot].origin
			var moved: float = Vector2(car.global_position.x - from.x, car.global_position.z - from.z).length()
			assert_true(moved < 0.6, "%s slot %d stays on its spawn (moved %.2f m)" % [id, slot, moved])
			assert_true(absf(car.global_position.y - from.y) < 1.5, "%s slot %d on the ground" % [id, slot])
			assert_true(car.global_basis.y.y > 0.95, "%s slot %d upright" % [id, slot])
			assert_eq(battle.combat.hulls[slot].hp, battle.combat.hulls[slot].max_hp, "%s slot %d undamaged" % [id, slot])
		battle.queue_free()
		await await_physics_frames(2)
