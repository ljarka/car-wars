## Autoload `HapticsDirector` (specs/game-design.md §10): priority-guarded waveform player. A new
## effect interrupts a running one only with equal or higher priority (real-time scheduling on
## RealClock). Amplitudes scaled by `haptics.master_strength` x the effect's category strength.
## Output: `AndroidBridge.vibrate_waveform(...)`, fallback `Input.vibrate_handheld`. Waveform shapes
## below are content (like a sound file); their strength is tuned via `haptics.*`.
## Public: `play(effect: StringName) -> bool`, `EFFECTS`, `last_effect`, `sink` (Callable
## `(timings_ms: PackedInt32Array, amplitudes: PackedInt32Array) -> void`, tests replace it).
## Reacts to `Authority.sim_event` (ADR 0015): any `hit_confirmed` with `source == "ram"` -> `ram_thud`
## (both cars feel a ram), other hits on `local_slot` -> `landing_thud`; own `boost_activated` ->
## `boost_kick`, own `boost_denied` / `special_denied` -> `denied_blip`. `SlowMoDirector` plays
## `ko_rumble` (KO Takedown) / `ram_thud` (Heavy Impact) on every `slow_mo_trigger`; a `compactor_grab`
## `crush` involving `local_slot` -> `compactor_crunch` (4 waves, T-013).
extends Node

const EFFECTS: Dictionary = {
	&"gear_tick": {"timings": [0, 12], "amps": [0, 110], "priority": 1,
		"strength": "haptics.gesture_tick_strength"},
	&"knob_grab": {"timings": [0, 10], "amps": [0, 120], "priority": 1,
		"strength": "haptics.gesture_tick_strength"},
	&"detent_tick": {"timings": [0, 10], "amps": [0, 110], "priority": 1,
		"strength": "haptics.detent_strength"},
	&"hard_launch": {"timings": [0, 28, 16, 36], "amps": [0, 150, 0, 95], "priority": 2,
		"strength": "haptics.throttle_rumble_strength"},
	&"hard_brake": {"timings": [0, 20, 16, 24], "amps": [0, 140, 0, 90], "priority": 2,
		"strength": "haptics.throttle_rumble_strength"},
	&"denied_blip": {"timings": [0, 10, 32, 10], "amps": [0, 80, 0, 80], "priority": 1,
		"strength": "haptics.gesture_tick_strength"},
	&"boost_kick": {"timings": [0, 26, 20, 55], "amps": [0, 190, 0, 120], "priority": 3,
		"strength": "haptics.boost_kick_strength"},
	&"weapon_recoil": {"timings": [0, 18, 22], "amps": [0, 200, 0], "priority": 2,
		"strength": "haptics.weapon_recoil_strength"},
	&"landing_thud": {"timings": [0, 55, 45], "amps": [0, 210, 70], "priority": 2,
		"strength": "haptics.impact_and_explosion_strength"},
	&"ram_thud": {"timings": [0, 80, 60], "amps": [0, 255, 100], "priority": 4,
		"strength": "haptics.impact_and_explosion_strength"},
	## T-012 KO Takedown (`SlowMoDirector`): boom, then a fading low rumble.
	&"ko_rumble": {"timings": [0, 140, 50, 220, 60, 320], "amps": [0, 255, 40, 190, 30, 110],
		"priority": 5, "strength": "haptics.ko_rumble_strength"},
	## T-013 Compactor crush: 4 rhythmic crunch waves over the 1.3 s crush.
	&"compactor_crunch": {"timings": [0, 110, 215, 110, 215, 110, 215, 110],
		"amps": [0, 255, 0, 235, 0, 215, 0, 200], "priority": 5,
		"strength": "haptics.compactor_crunch_strength"},
	## T-025 INCOMING! missile/mortar lock heartbeat: urgent subtle double-pulse.
	&"incoming_heartbeat": {"timings": [0, 22, 48, 22], "amps": [0, 145, 0, 115], "priority": 2,
		"strength": "haptics.gesture_tick_strength"},
}

var sink: Callable = _default_sink
var last_effect: StringName = &""
var _busy_until_ms: float = -INF
var _busy_priority: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Authority.sim_event.connect(_on_sim_event)


func _on_sim_event(kind: StringName, data: Dictionary) -> void:
	match kind:
		&"hit_confirmed":
			if int(data.get("hp_after", 1)) <= 0:
				play(&"ko_rumble")
			elif str(data.get("source", "")) == "ram":
				play(&"ram_thud")
			elif data.has("target") and data["target"] is int and int(data["target"]) == Authority.local_slot:
				play(&"landing_thud")
		&"weapon_fired":
			if data.has("player_slot") and data["player_slot"] is int and int(data["player_slot"]) == Authority.local_slot:
				play(&"weapon_recoil")
		&"special_fired":
			if data.has("player_slot") and data["player_slot"] is int and int(data["player_slot"]) == Authority.local_slot:
				play(&"weapon_recoil")
		&"pickup_collected":
			if data.has("player_slot") and data["player_slot"] is int and int(data["player_slot"]) == Authority.local_slot:
				play(&"gear_tick")
		&"boost_activated":
			if data.has("player_slot") and data["player_slot"] is int \
					and int(data["player_slot"]) == Authority.local_slot:
				play(&"boost_kick")
		&"compactor_grab":
			if str(data.get("phase", "")) == "crush" and (int(data.get("crusher_slot", -1)) == Authority.local_slot
					or int(data.get("victim_slot", -1)) == Authority.local_slot):
				play(&"compactor_crunch")
		&"boost_denied", &"special_denied":
			if data.has("player_slot") and data["player_slot"] is int \
					and int(data["player_slot"]) == Authority.local_slot:
				play(&"denied_blip")


func reset() -> void:
	_busy_until_ms = -INF
	_busy_priority = 0


## Plays `effect` unless a higher-priority effect is still running or the strength is 0.
func play(effect: StringName) -> bool:
	if not EFFECTS.has(effect):
		push_error("HapticsDirector: unknown effect %s" % effect)
		return false
	var spec: Dictionary = EFFECTS[effect]
	var scale: float = Tuning.get_float("haptics.master_strength") * Tuning.get_float(str(spec["strength"]))
	if scale <= 0.0:
		return false
	var now: float = RealClock.now_ms()
	var priority: int = spec["priority"]
	if now < _busy_until_ms and priority < _busy_priority:
		return false
	var timings: PackedInt32Array = PackedInt32Array(spec["timings"])
	var amps: PackedInt32Array = PackedInt32Array()
	var duration: int = 0
	for i: int in timings.size():
		amps.append(clampi(roundi(float(spec["amps"][i]) * scale), 0, 255))
		duration += timings[i]
	_busy_until_ms = now + duration
	_busy_priority = priority
	last_effect = effect
	sink.call(timings, amps)
	return true


func _default_sink(timings: PackedInt32Array, amps: PackedInt32Array) -> void:
	if AndroidBridge.vibrate_waveform(timings, amps, -1):
		return
	var duration: int = 0
	var peak: int = 0
	for i: int in timings.size():
		duration += timings[i]
		peak = maxi(peak, amps[i])
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(duration, peak / 255.0)
