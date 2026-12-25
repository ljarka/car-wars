## T-059 co-op capture fixture (ADR 0007): two players (driven by `BotBrain` here) against two bots
## with the co-op HUD. `./scripts/capture-scene.sh res://tests/capture/coop_battle_capture.tscn
## out.png --frames 270`; `player_down` wrecks the local player at once (spectator camera).
extends Node

const BOT_OFFSET: Vector3 = Vector3(2.0, 0.5, -20.0)

@export var arena_id: String = ArenaRegistry.DESERT_CANYON
@export var player_down: bool = false

var _battle: BattleScene = null
var _staged: bool = false
var _brains: Array[BotBrain] = []


func _ready() -> void:
	_battle = (load("res://ui/battle_scene.tscn") as PackedScene).instantiate() as BattleScene
	_battle.configure(arena_id, VehicleRegistry.VIPER, VehicleRegistry.CRUSHER, 5)
	_battle.bot_vehicles = PackedStringArray([VehicleRegistry.BRUISER, VehicleRegistry.INTERCEPTOR])
	add_child(_battle)
	var points: WaypointPath = ArenaBuilder.waypoints(_battle.arena.get("layout") as Dictionary)
	for slot: int in Teams.PLAYERS:
		var brain := BotBrain.new()
		brain.setup(slot, _battle.get_car(2 + slot), _battle.combat, points, BotBrain.Difficulty.NORMAL, slot)
		_brains.append(brain)
		_battle.set_car_driver(slot, brain)


## First fighting frame: the bots jump right in front of the players, so a short capture shows a fight.
func _process(_delta: float) -> void:
	if _staged or _battle.match_controller.phase != MatchController.Phase.FIGHTING:
		return
	_staged = true
	for slot: int in Teams.PLAYERS:
		var ahead: Transform3D = _battle.get_car(slot).global_transform.translated_local(BOT_OFFSET)
		_battle.get_car(Teams.PLAYERS + slot).global_transform = ahead.rotated_local(Vector3.UP, PI)
	_battle.combat.hulls[1].apply_damage(60, "test")
	if player_down:
		_battle.combat.hulls[0].apply_damage(9999, "test")


func _exit_tree() -> void:
	for brain: BotBrain in _brains:
		brain.teardown()
