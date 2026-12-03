## Automated README screenshot generator (T-021, ADR 0007, ADR 0013).
## Started by `scripts/capture-screenshots.sh` windowed (`--rendering-method mobile --fixed-fps 60
## --resolution 1280x720`): renders all 6 deterministic PNGs into `--out-dir=/abs/docs/screenshots`.
## Optional `--shot=<filename>` renders only a single shot.
extends Node

const GRID: int = 48
const COLOR_EPSILON: float = 0.02
const MIN_BYTES: int = 20480

const ALL_SHOTS: Array = [
	"01-title-menu.png",
	"02-garage-crusher.png",
	"03-desert-sky-mortar.png",
	"04-rooftop-compactor-slowmo.png",
	"05-scrapyard-bass-quake.png",
	"06-tuning-and-debug.png",
]


class ScriptedDriver:
	extends RefCounted
	var fire_from: int = -1
	var special_at: int = -1
	var throttle_val: float = 0.0
	var steer_val: float = 0.0
	var _ticks: int = 0
	var _sp_cnt: int = 0

	func next_input(_car: ChassisPhysics, _delta: float) -> PlayerInput:
		_ticks += 1
		var inp: PlayerInput = PlayerInput.new()
		inp.throttle = throttle_val
		inp.steer = steer_val
		inp.fire_held = fire_from >= 0 and _ticks >= fire_from
		if special_at >= 0 and _ticks == special_at:
			_sp_cnt = (_sp_cnt + 1) & 0xFF
		inp.special_counter = _sp_cnt
		return inp


func _ready() -> void:
	var out_dir: String = ""
	var only_shot: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out-dir="):
			out_dir = arg.trim_prefix("--out-dir=")
		elif arg.begins_with("--shot="):
			only_shot = arg.trim_prefix("--shot=")
	if out_dir.is_empty():
		_finish(2, "usage: -- --out-dir=/abs/dir [--shot=01-title-menu.png]")
		return
	DirAccess.make_dir_recursive_absolute(out_dir)
	TranslationServer.set_locale("en")
	var shots: Array = [only_shot] if not only_shot.is_empty() else ALL_SHOTS
	for name: String in shots:
		var ok: bool = await _run_shot(name, out_dir.path_join(name))
		if not ok:
			return
	_finish(0, "CARWARS_SCREENSHOTS_OK count=%d" % shots.size())


func _run_shot(shot_name: String, out_path: String) -> bool:
	_reset_state()
	match shot_name:
		"01-title-menu.png":
			return await _shot_title(out_path)
		"02-garage-crusher.png":
			return await _shot_garage(out_path)
		"03-desert-sky-mortar.png":
			return await _shot_desert_mortar(out_path)
		"04-rooftop-compactor-slowmo.png":
			return await _shot_rooftop_compactor(out_path)
		"05-scrapyard-bass-quake.png":
			return await _shot_scrapyard_bass_quake(out_path)
		"06-tuning-and-debug.png":
			return await _shot_tuning_and_debug(out_path)
		_:
			_finish(2, "unknown shot: %s" % shot_name)
			return false


func _shot_title(out_path: String) -> bool:
	var p: ProfileStore = ProfileStore.new("user://cap_readme_profile.json")
	p.nickname = "Max"
	p.wins = 12
	p.losses = 3
	p.language = "en"
	var scr: TitleScreen = (load("res://ui/title_screen.tscn") as PackedScene).instantiate() as TitleScreen
	scr.set_profile(p)
	add_child(scr)
	var ok: bool = await _capture(out_path, 12)
	scr.queue_free()
	await _wait_frames(3)
	return ok


func _shot_garage(out_path: String) -> bool:
	var scr: GarageScreen = (load("res://ui/garage_screen.tscn") as PackedScene).instantiate() as GarageScreen
	scr.selected_car = VehicleRegistry.CRUSHER
	add_child(scr)
	scr.select_car(VehicleRegistry.CRUSHER)
	var ok: bool = await _capture(out_path, 12)
	scr.queue_free()
	await _wait_frames(3)
	return ok


func _shot_desert_mortar(out_path: String) -> bool:
	var b: BattleScene = await _spawn_battle(ArenaRegistry.DESERT_CANYON,
			VehicleRegistry.INTERCEPTOR, VehicleRegistry.VIPER, 103)
	var c0: ChassisPhysics = b.get_car(0)
	var c1: ChassisPhysics = b.get_car(1)
	_place_car(c0, Vector3(-22.0, 0.9, 14.0), 0.0)
	_place_car(c1, Vector3(-22.0, 0.9, -12.0), PI)
	b.combat.loadouts[0].equip_standard(WeaponRegistry.SKY_MORTAR)
	var d0: ScriptedDriver = ScriptedDriver.new()
	d0.fire_from = 2
	d0.throttle_val = 0.25
	var d1: ScriptedDriver = ScriptedDriver.new()
	d1.throttle_val = 0.1
	b.set_car_driver(0, d0)
	b.set_car_driver(1, d1)
	b.camera.snap()
	var ok: bool = await _capture(out_path, 42)
	await _free_battle(b)
	return ok


func _shot_rooftop_compactor(out_path: String) -> bool:
	var b: BattleScene = await _spawn_battle(ArenaRegistry.ROOFTOP_HELIPAD,
			VehicleRegistry.CRUSHER, VehicleRegistry.BRUISER, 104)
	var c0: ChassisPhysics = b.get_car(0)
	var c1: ChassisPhysics = b.get_car(1)
	_place_car(c0, Vector3(0.0, 1.35, 3.0), 0.0)
	_place_car(c1, Vector3(0.0, 1.35, -3.2), PI)
	b.combat.loadouts[0].add_charges(1)
	var d0: ScriptedDriver = ScriptedDriver.new()
	d0.special_at = 2
	var d1: ScriptedDriver = ScriptedDriver.new()
	b.set_car_driver(0, d0)
	b.set_car_driver(1, d1)
	b.camera.snap()
	var ok: bool = await _capture(out_path, 40)
	await _free_battle(b)
	return ok


func _shot_scrapyard_bass_quake(out_path: String) -> bool:
	var b: BattleScene = await _spawn_battle(ArenaRegistry.SCRAPYARD_RING,
			VehicleRegistry.BRUISER, VehicleRegistry.INTERCEPTOR, 105)
	var c0: ChassisPhysics = b.get_car(0)
	var c1: ChassisPhysics = b.get_car(1)
	_place_car(c0, Vector3(0.0, 1.0, 5.0), 0.0)
	_place_car(c1, Vector3(2.0, 1.0, -4.0), PI)
	b.combat.loadouts[0].add_charges(1)
	var d0: ScriptedDriver = ScriptedDriver.new()
	d0.special_at = 3
	d0.throttle_val = 0.35
	var d1: ScriptedDriver = ScriptedDriver.new()
	b.set_car_driver(0, d0)
	b.set_car_driver(1, d1)
	b.camera.snap()
	var ok: bool = await _capture(out_path, 22)
	await _free_battle(b)
	return ok


func _shot_tuning_and_debug(out_path: String) -> bool:
	var b: BattleScene = await _spawn_battle(ArenaRegistry.PRAIRIE_FARM,
			VehicleRegistry.VIPER, VehicleRegistry.CRUSHER, 106)
	b.set_car_driver(0, ScriptedDriver.new())
	b.set_car_driver(1, ScriptedDriver.new())
	b.camera.snap()
	DebugOverlay.toggle()
	TuningPanel.open()
	TuningPanel.show_tab("driving")
	var ok: bool = await _capture(out_path, 16)
	TuningPanel.close()
	DebugOverlay.toggle()
	await _free_battle(b)
	return ok


func _spawn_battle(arena_id: String, car0: String, car1: String, seed_val: int) -> BattleScene:
	Tuning.set_value("match.countdown_s", 0.5)
	var b: BattleScene = (load("res://ui/battle_scene.tscn") as PackedScene).instantiate() as BattleScene
	b.configure(arena_id, car0, car1, seed_val, true)
	add_child(b)
	await _wait_frames(72)  # wait past 0.5 s countdown + GO! banner + VFX prewarm
	return b


func _free_battle(b: BattleScene) -> void:
	SlowMoDirector.cancel(&"capture")
	Engine.time_scale = 1.0
	b.queue_free()
	await _wait_frames(4)
	Authority.reset()


func _place_car(car: ChassisPhysics, pos: Vector3, yaw: float) -> void:
	var xform: Transform3D = Transform3D(Basis(Vector3.UP, yaw), pos)
	var st: CarState = CarState.from_transform(xform, Vector3.ZERO, Vector3.ZERO)
	car.queue_correction(st, 1.0)
	car.reset_physics_interpolation()


func _reset_state() -> void:
	SlowMoDirector.cancel(&"capture")
	Engine.time_scale = 1.0
	get_tree().paused = false
	Tuning.reset_all()
	Authority.reset()


func _capture(out_path: String, frames: int) -> bool:
	await _wait_frames(frames)
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	if _is_single_color(image):
		_finish(3, "single-color capture: %s" % out_path)
		return false
	if image.save_png(out_path) != OK:
		_finish(4, "cannot save %s" % out_path)
		return false
	var f: FileAccess = FileAccess.open(out_path, FileAccess.READ)
	var size: int = f.get_length() if f != null else 0
	if size < MIN_BYTES:
		_finish(4, "capture too small (%d B): %s" % [size, out_path])
		return false
	print("CARWARS_SHOT_OK %s (%d bytes)" % [out_path, size])
	return true


func _wait_frames(n: int) -> void:
	for _i: int in maxi(n, 1):
		await get_tree().process_frame


func _is_single_color(image: Image) -> bool:
	var first: Color = image.get_pixel(0, 0)
	for gy: int in GRID:
		for gx: int in GRID:
			var x: int = gx * (image.get_width() - 1) / (GRID - 1)
			var y: int = gy * (image.get_height() - 1) / (GRID - 1)
			var c: Color = image.get_pixel(x, y)
			if absf(c.r - first.r) + absf(c.g - first.g) + absf(c.b - first.b) > COLOR_EPSILON:
				return false
	return true


func _finish(code: int, message: String) -> void:
	print(message)
	get_tree().quit(code)
