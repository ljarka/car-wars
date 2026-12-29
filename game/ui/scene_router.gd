## Autoload `SceneRouter` (T-020, specs/game-design.md §1): owns the full Solo navigation loop
## (Title -> Garage -> Arena Select -> Battle -> Results -> Rematch / Title) plus Settings,
## Sandbox (T-034: Garage -> Arena Select -> Sandbox) and 2P Wireless. Resets
## `Engine.time_scale`, cancels slow-mo and unpauses on every transition with zero orphan nodes.
extends Node

const TITLE_SCENE: String = "res://ui/title_screen.tscn"
const SETTINGS_SCENE: String = "res://ui/settings_screen.tscn"
const GARAGE_SCENE: String = "res://ui/garage_screen.tscn"
const ARENA_SELECT_SCENE: String = "res://ui/arena_select_screen.tscn"
const BATTLE_SCENE: String = "res://ui/battle_scene.tscn"
const RESULTS_SCENE: String = "res://ui/results_screen.tscn"
const SANDBOX_SCENE: String = "res://arenas/sandbox/sandbox.tscn"
const NET_SPIKE_SCENE: String = "res://ui/net_spike.tscn"
const WIRELESS_LOBBY_SCENE: String = "res://ui/wireless_lobby.tscn"
const MISSION_SCENE: String = "res://missions/mission_scene.tscn"

signal screen_changed(screen: Node)

var profile: ProfileStore = null
var selected_car: String = VehicleRegistry.CRUSHER
var selected_arena: String = ArenaRegistry.DESERT_CANYON
var selected_mission_arena: String = ArenaRegistry.EDUCATION_TOWN
var selected_difficulty: int = BotBrain.Difficulty.NORMAL
var current_screen: Node = null
## T-063: Title -> TOURNAMENT ladder and its fights.
var tournament: TournamentFlow = TournamentFlow.new(self)

var _host_parent: Node = null
var _last_seed: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	profile = ProfileStore.load_default()
	profile.apply_locale()
	profile.apply_quality(Tuning.config, get_tree().root, false, Tuning.set_value)
	AudioCatalog.set_sfx_enabled(profile.audio_sfx)
	_load_vehicle_packs()
	_load_arena_packs()
	if VehicleRegistry.has(profile.preferred_car):
		selected_car = profile.preferred_car
	call_deferred("_wire_boot_scene")


## T-027b: installed vehicle packs (ADR 0023) are loaded once at boot; rejected folders are logged.
func _load_vehicle_packs() -> void:
	var results: Dictionary = PackLoader.scan()
	for folder: String in results.keys():
		var problems: PackedStringArray = results[folder]
		var line: String = "[packs] %s %s" % [folder, "loaded" if problems.is_empty() else "rejected: " + "; ".join(problems)]
		print(line)  # logcat / stdout: device-side pack problems without opening DBG
		if not problems.is_empty():
			FlightLog.note(FlightRecorder.Category.ERR, line)


## T-056a: installed arena packs are loaded once at boot; rejected folders are logged.
func _load_arena_packs() -> void:
	var results: Dictionary = ArenaPackLoader.scan()
	for folder: String in results.keys():
		var problems: PackedStringArray = results[folder]
		var line: String = "[arena_packs] %s %s" % [folder, "loaded" if problems.is_empty() else "rejected: " + "; ".join(problems)]
		print(line)
		if not problems.is_empty():
			FlightLog.note(FlightRecorder.Category.ERR, line)


## Optional container host for tests so SceneRouter does not replace the test runner scene.
func set_host(parent: Node) -> void:
	_host_parent = parent
	current_screen = null


func clear_host() -> void:
	if current_screen != null and is_instance_valid(current_screen):
		if current_screen.get_parent() != null:
			current_screen.get_parent().remove_child(current_screen)
		current_screen.free()
	current_screen = null
	_host_parent = null
	reset_runtime_state()


func goto_title() -> TitleScreen:
	var scr: TitleScreen = (load(TITLE_SCENE) as PackedScene).instantiate() as TitleScreen
	scr.set_profile(profile)
	_swap_to(scr)
	_wire_title(scr)
	return scr


func goto_settings() -> SettingsScreen:
	var scr: SettingsScreen = (load(SETTINGS_SCENE) as PackedScene).instantiate() as SettingsScreen
	scr.set_profile(profile)
	_swap_to(scr)
	scr.back_requested.connect(func() -> void: call_deferred("goto_title"))
	return scr


func goto_garage() -> GarageScreen:
	var scr: GarageScreen = (load(GARAGE_SCENE) as PackedScene).instantiate() as GarageScreen
	scr.set_profile(profile)
	scr.selected_car = selected_car
	_swap_to(scr)
	scr.back_requested.connect(func() -> void: call_deferred("goto_title"))
	scr.car_confirmed.connect(func(car_id: String) -> void:
		selected_car = car_id
		call_deferred("goto_arena_select"))
	return scr


## Solo only: 2P picks the same screens inside the lobby after connecting (`LobbyPickFlow`).
func goto_arena_select() -> ArenaSelectScreen:
	var scr: ArenaSelectScreen = (load(ARENA_SELECT_SCENE) as PackedScene).instantiate() as ArenaSelectScreen
	scr.selected_arena = selected_arena
	scr.selected_difficulty = selected_difficulty
	_swap_to(scr)
	scr.back_requested.connect(func() -> void: call_deferred("goto_garage"))
	scr.arena_confirmed.connect(func(arena_id: String, diff: int) -> void:
		selected_arena = arena_id
		selected_difficulty = diff
		call_deferred("goto_battle"))
	return scr


func goto_battle(seed_val: int = 0) -> BattleScene:
	_last_seed = seed_val if seed_val > 0 else int(Time.get_ticks_usec() & 0x7FFFFFFF)
	var opp_car: String = _pick_opponent_car(selected_car)
	var battle: BattleScene = (load(BATTLE_SCENE) as PackedScene).instantiate() as BattleScene
	battle.bot_difficulty = selected_difficulty as BotBrain.Difficulty
	battle.configure(selected_arena, selected_car, opp_car, _last_seed, true)
	_swap_to(battle)
	if battle.match_controller != null:
		battle.match_controller.match_finished.connect(
				func(winner: int, hw: int, gw: int) -> void:
					if profile != null and winner >= 0:
						profile.record_match(winner == BattleScene.PLAYER_SLOT)
						profile.save()
					var dmg: int = int(battle.match_controller.total_damage[BattleScene.PLAYER_SLOT]) \
							if battle.match_controller.total_damage.size() > 0 else 0
					call_deferred("goto_results", winner, hw, gw, dmg))
	return battle


func goto_results(winner_slot: int, host_wins: int, guest_wins: int,
		player_damage: int) -> ResultsScreen:
	var scr: ResultsScreen = (load(RESULTS_SCENE) as PackedScene).instantiate() as ResultsScreen
	scr.configure(winner_slot, BattleScene.PLAYER_SLOT, host_wins, guest_wins, player_damage, profile)
	_swap_to(scr)
	scr.rematch_pressed.connect(func() -> void: call_deferred("goto_battle"))
	scr.back_pressed.connect(func() -> void: call_deferred("goto_title"))
	return scr


func goto_sandbox() -> Node:
	var scr: Node = (load(SANDBOX_SCENE) as PackedScene).instantiate()
	_swap_to(scr)
	return scr


## T-054/T-055: Title -> MISSIONS picks car (Garage, packs too) -> mission arena -> MissionScene.
func goto_missions_garage() -> GarageScreen:
	var scr: GarageScreen = goto_garage()
	_disconnect_all(scr.car_confirmed)
	scr.car_confirmed.connect(func(car_id: String) -> void:
		selected_car = car_id
		call_deferred("goto_missions_arena"))
	return scr


func goto_missions_arena() -> ArenaSelectScreen:
	var scr: ArenaSelectScreen = (load(ARENA_SELECT_SCENE) as PackedScene).instantiate() as ArenaSelectScreen
	scr.for_missions = true
	scr.selected_arena = selected_mission_arena
	_swap_to(scr)
	scr.back_requested.connect(func() -> void: call_deferred("goto_missions_garage"))
	scr.arena_confirmed.connect(func(arena_id: String, _diff: int) -> void:
		selected_mission_arena = arena_id
		call_deferred("goto_missions", arena_id))
	return scr


func goto_missions(arena_id: String = "") -> MissionScene:
	var chosen: String = arena_id if not arena_id.is_empty() else selected_mission_arena
	var scr: MissionScene = (load(MISSION_SCENE) as PackedScene).instantiate() as MissionScene
	scr.configure(chosen, selected_car, profile)
	_swap_to(scr)
	scr.quit_requested.connect(func() -> void: call_deferred("goto_title"))
	return scr


## T-034: Title -> SANDBOX picks any car (packs too), then any arena or the test field.
func goto_sandbox_garage() -> GarageScreen:
	var scr: GarageScreen = goto_garage()
	_disconnect_all(scr.car_confirmed)
	scr.car_confirmed.connect(func(car_id: String) -> void:
		selected_car = car_id
		call_deferred("goto_sandbox_arena"))
	return scr


func goto_sandbox_arena() -> ArenaSelectScreen:
	var scr: ArenaSelectScreen = (load(ARENA_SELECT_SCENE) as PackedScene).instantiate() as ArenaSelectScreen
	scr.for_sandbox = true
	scr.selected_arena = SandboxWorld.arena_id
	_swap_to(scr)
	scr.back_requested.connect(func() -> void: call_deferred("goto_sandbox_garage"))
	scr.arena_confirmed.connect(func(arena_id: String, _diff: int) -> void:
		SandboxWorld.arena_id = arena_id
		SandboxVehicles.player_vehicle = selected_car
		call_deferred("goto_sandbox"))
	return scr


static func _disconnect_all(sig: Signal) -> void:
	for c: Dictionary in sig.get_connections():
		sig.disconnect(c["callable"] as Callable)


## T-023: 2P opens the Shared Lobby first (connect, then pick); the T-008c spike stays in Sandbox.
func goto_multiplayer() -> Node:
	var scr: Node = (load(WIRELESS_LOBBY_SCENE) as PackedScene).instantiate()
	_swap_to(scr)
	return scr


func _wire_boot_scene() -> void:
	if _host_parent != null:
		return
	var cur: Node = get_tree().current_scene
	if cur is TitleScreen:
		current_screen = cur
		var ts: TitleScreen = cur as TitleScreen
		ts.set_profile(profile)
		_wire_title(ts)


func _wire_title(scr: TitleScreen) -> void:
	scr.solo_pressed.connect(func() -> void: call_deferred("goto_garage"))
	scr.multiplayer_pressed.connect(func() -> void: call_deferred("goto_multiplayer"))
	scr.settings_pressed.connect(func() -> void: call_deferred("goto_settings"))
	scr.sandbox_pressed.connect(func() -> void: call_deferred("goto_sandbox_garage"))
	scr.tournament_pressed.connect(func() -> void: tournament.goto_ladder.call_deferred())
	scr.missions_pressed.connect(func() -> void: call_deferred("goto_missions_garage"))


func _swap_to(next: Node) -> void:
	reset_runtime_state()
	var old: Node = current_screen
	# Never remove_child() mid-stack (input dispatch / deferred flush): the old screen's
	# _exit_tree tears down live transports, and a synchronous removal there re-enters the
	# tree while it processes (owner crash 2026-12-05: native trap on 2P Host -> Back).
	# queue_free() removes it at the safe end-of-frame flush instead.
	if _host_parent != null:
		if old != null and is_instance_valid(old):
			old.queue_free()
		_host_parent.add_child(next)
	else:
		if old == null:
			old = get_tree().current_scene
		if old != null and is_instance_valid(old):
			old.queue_free()
		get_tree().root.add_child(next)
		get_tree().current_scene = next
	current_screen = next
	screen_changed.emit(next)


func reset_runtime_state() -> void:
	SlowMoDirector.cancel(&"scene_transition")
	Engine.time_scale = 1.0
	if get_tree() != null:
		get_tree().paused = false
	OrientationLock.apply(false)


static func _pick_opponent_car(player_car: String) -> String:
	var idx: int = GarageScreen.ROSTER.find(player_car)
	if idx < 0:
		return VehicleRegistry.INTERCEPTOR
	return str(GarageScreen.ROSTER[(idx + 1) % GarageScreen.ROSTER.size()])
