## 2P pick flow (owner 2026-12-06): once the link connects, BOTH players pick a car on the solo
## Garage, then the Host alone picks the arena on Arena Select (`for_2p`); the Guest skips it.
## The screens are overlays inside the lobby's `UiLayer`, so the transport stays alive.
## Picks go straight to `session` (`set_car` / Host `set_arena`) and `SceneRouter`; opening the
## Garage un-READYs, confirming the last screen = READY (the lobby shows its waiting panel).
## Public: `layer`, `session`, `car`, `arena`, `mode`, `open_garage(car_id, is_host, arena_id)`,
## `open_arena()`, `close()`, `is_open()`; signals `finished()`, `cancelled()` (Back on the Garage).
class_name LobbyPickFlow
extends Node

signal finished
signal cancelled

const GARAGE_SCENE: String = "res://ui/garage_screen.tscn"
const ARENA_SCENE: String = "res://ui/arena_select_screen.tscn"

var layer: Node = null
var session: MatchSession = null
var car: String = VehicleRegistry.CRUSHER
var arena: String = ArenaRegistry.DESERT_CANYON

## Host's match mode (duel / co-op vs. bots, T-059); kept between picks and rematches.
var mode: LobbyMode = LobbyMode.new()
var _is_host: bool = false
var _screen: Control = null


func is_open() -> bool:
	return _screen != null and is_instance_valid(_screen)


func open_garage(car_id: String, is_host: bool, arena_id: String) -> GarageScreen:
	_is_host = is_host
	car = car_id
	arena = arena_id
	if session != null:
		session.set_ready(false)
	var g: GarageScreen = (load(GARAGE_SCENE) as PackedScene).instantiate() as GarageScreen
	if SceneRouter != null and SceneRouter.profile != null:
		g.set_profile(SceneRouter.profile)
	g.selected_car = car_id
	g.next_label_key = "GARAGE_NEXT_2P" if is_host else "GARAGE_NEXT_WAIT"
	g.back_requested.connect(func() -> void: cancelled.emit())
	g.car_confirmed.connect(_on_car_confirmed)
	_show(g)
	return g


func open_arena() -> ArenaSelectScreen:
	var a: ArenaSelectScreen = (load(ARENA_SCENE) as PackedScene).instantiate() as ArenaSelectScreen
	a.for_2p = true
	a.selected_arena = arena
	a.selected_difficulty = mode.difficulty
	a.mode_row.coop = mode.coop
	a.back_requested.connect(func() -> void: open_garage(car, _is_host, arena))
	a.arena_confirmed.connect(func(arena_id: String, diff: int) -> void:
		arena = arena_id
		mode.coop = a.mode_row.coop
		mode.difficulty = diff
		SceneRouter.selected_arena = arena_id
		if session != null:
			session.mode = mode
			session.set_arena(arena_id)
		_finish())
	_show(a)
	return a


func close() -> void:
	if is_open():
		_screen.queue_free()
	_screen = null


func _on_car_confirmed(car_id: String) -> void:
	car = car_id
	SceneRouter.selected_car = car_id
	if session != null:
		session.set_car(car_id)
	if _is_host:
		open_arena()
		return
	_finish()


func _finish() -> void:
	close()
	finished.emit()
	if session != null:
		session.set_ready(true)


func _show(next: Control) -> void:
	close()
	_screen = next
	(layer if layer != null else self).add_child(next)
