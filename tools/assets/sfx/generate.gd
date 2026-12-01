## Deterministic car-impact SFX generator (ADR 0016 item 6, CC0 1.0).
## Run through `./scripts/build-assets.sh sfx` (pinned Godot, headless):
##   godot --headless --path game -s <this file> -- <out_dir>
## Writes zero-latency 16-bit PCM WAVs (0 ms leading silence) into `game/assets/generated/sfx/`:
##   car_impact_light_0..2.wav  (bumper / wall thud + fender crunch)
##   car_impact_heavy_0..2.wav  (heavy chassis slam + sheet-metal crumple + debris crackle)
extends SceneTree

const SAMPLE_RATE: int = 44100
const BASE_SEED: int = 8411


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("usage: -- <out_dir>")
		quit(2)
		return
	var out: String = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	for i: int in 3:
		_save_wav(_synth_impact(false, BASE_SEED + i * 37), out, "car_impact_light_%d.wav" % i)
		_save_wav(_synth_impact(true, BASE_SEED + 1000 + i * 53), out, "car_impact_heavy_%d.wav" % i)
	for i: int in 2:
		_save_wav(_synth_landing(BASE_SEED + 2000 + i * 71), out, "car_landing_%d.wav" % i)
	quit(0)


func _synth_impact(heavy: bool, seed_val: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var dur: float = rng.randf_range(0.42, 0.52) if heavy else rng.randf_range(0.24, 0.30)
	var n: int = int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)

	# Pitch-swept chassis thud parameters.
	var f_start: float = rng.randf_range(125.0, 150.0) if heavy else rng.randf_range(155.0, 185.0)
	var f_end: float = rng.randf_range(38.0, 48.0) if heavy else rng.randf_range(55.0, 68.0)
	var thud_decay: float = 11.0 if heavy else 18.0
	var phase: float = 0.0

	# Damped metallic frame modes (inharmonic, low enough to read as steel bodywork).
	var modes: PackedFloat32Array = PackedFloat32Array([
		rng.randf_range(210.0, 260.0),
		rng.randf_range(370.0, 440.0),
		rng.randf_range(640.0, 760.0),
		rng.randf_range(1050.0, 1280.0),
	])
	var mode_phases: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])

	# Simple 1-pole filter states for band-passed sheet-metal crunch & high debris crackle.
	var lp_hi: float = 0.0
	var lp_lo: float = 0.0
	var lp_deb: float = 0.0
	var crunch_flutter_hz: float = rng.randf_range(34.0, 52.0)
	var crunch_decay: float = 7.5 if heavy else 13.0
	var dt: float = 1.0 / float(SAMPLE_RATE)
	var peak: float = 0.0001

	for i: int in n:
		var t: float = float(i) * dt
		# 1. Heavy chassis sub-thud (immediate attack at t=0, rapid pitch drop).
		var f_now: float = f_end + (f_start - f_end) * exp(-t * 36.0)
		phase += TAU * f_now * dt
		var thud: float = sin(phase) * exp(-t * thud_decay) * (1.15 if heavy else 0.95)

		# 2. Sheet-metal crumple (band-shaped noise with gritty flutter envelope).
		var white: float = rng.randf_range(-1.0, 1.0)
		lp_hi += (white - lp_hi) * (0.24 if heavy else 0.20)
		lp_lo += (white - lp_lo) * 0.045
		var band: float = lp_hi - lp_lo
		var flutter: float = 0.62 + 0.38 * sin(TAU * crunch_flutter_hz * t)
		var crunch: float = band * exp(-t * crunch_decay) * flutter * (1.35 if heavy else 0.85)

		# 3. Damped steel body resonances.
		var metal: float = 0.0
		for m: int in modes.size():
			mode_phases[m] += TAU * modes[m] * dt
			var m_decay: float = (14.0 + float(m) * 9.0) * (0.85 if heavy else 1.15)
			metal += sin(mode_phases[m]) * exp(-t * m_decay) * (0.14 / (1.0 + float(m) * 0.5))

		# 4. Short bumper/debris crackle bursts (especially on heavy impacts).
		lp_deb += (white - lp_deb) * 0.55
		var hp_deb: float = white - lp_deb
		var burst: float = 1.0 if (t < 0.035 or (heavy and t > 0.055 and t < 0.14 and absf(white) > 0.72)) else 0.2
		var debris: float = hp_deb * exp(-t * (16.0 if heavy else 26.0)) * burst * (0.55 if heavy else 0.25)

		# 1 ms ramp-in (zero click, zero perceived delay) + smooth tail fade-out.
		var env_in: float = clampf(t / 0.001, 0.0, 1.0)
		var env_out: float = clampf((dur - t) / 0.025, 0.0, 1.0)
		var raw: float = (thud + crunch + metal + debris) * env_in * env_out
		var sample: float = tanh(raw * (1.55 if heavy else 1.25))
		buf[i] = sample
		peak = maxf(peak, absf(sample))

	var gain: float = 0.89 / peak
	for i: int in n:
		buf[i] *= gain
	return buf


func _synth_landing(seed_val: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var dur: float = rng.randf_range(0.30, 0.36)
	var n: int = int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var f_start: float = rng.randf_range(95.0, 112.0)
	var f_end: float = rng.randf_range(30.0, 38.0)
	var phase: float = 0.0
	var spring_f: float = rng.randf_range(165.0, 195.0)
	var spring_phase: float = 0.0
	var lp_grav: float = 0.0
	var lp_sub: float = 0.0
	var dt: float = 1.0 / float(SAMPLE_RATE)
	var peak: float = 0.0001
	for i: int in n:
		var t: float = float(i) * dt
		# Deep tyre + chassis bottom-out slam.
		var f_now: float = f_end + (f_start - f_end) * exp(-t * 28.0)
		phase += TAU * f_now * dt
		var slam: float = sin(phase) * exp(-t * 9.5) * 1.4
		# Damped suspension bump-stop thump.
		spring_phase += TAU * spring_f * dt
		var stop_thump: float = sin(spring_phase) * exp(-t * 22.0) * 0.45
		# Short dirt/gravel splash under all four tyres.
		var white: float = rng.randf_range(-1.0, 1.0)
		lp_grav += (white - lp_grav) * 0.16
		lp_sub += (white - lp_sub) * 0.025
		var gravel: float = (lp_grav - lp_sub) * exp(-t * 11.0) * 0.75
		var env_in: float = clampf(t / 0.001, 0.0, 1.0)
		var env_out: float = clampf((dur - t) / 0.03, 0.0, 1.0)
		var sample: float = tanh((slam + stop_thump + gravel) * 1.45) * env_in * env_out
		buf[i] = sample
		peak = maxf(peak, absf(sample))
	var gain: float = 0.90 / peak
	for i: int in n:
		buf[i] *= gain
	return buf


func _save_wav(samples: PackedFloat32Array, dir: String, file_name: String) -> void:
	var path: String = dir.path_join(file_name)
	var data_bytes: int = samples.size() * 2
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("cannot open " + path)
		return
	f.big_endian = false
	f.store_buffer("RIFF".to_ascii_buffer())
	f.store_32(36 + data_bytes)
	f.store_buffer("WAVE".to_ascii_buffer())
	f.store_buffer("fmt ".to_ascii_buffer())
	f.store_32(16)  # PCM chunk size
	f.store_16(1)   # PCM format
	f.store_16(1)   # mono
	f.store_32(SAMPLE_RATE)
	f.store_32(SAMPLE_RATE * 2)  # byte rate
	f.store_16(2)   # block align
	f.store_16(16)  # bits per sample
	f.store_buffer("data".to_ascii_buffer())
	f.store_32(data_bytes)
	var pcm := PackedByteArray()
	pcm.resize(data_bytes)
	for i: int in samples.size():
		var s: int = clampi(roundi(samples[i] * 32767.0), -32768, 32767)
		pcm.encode_s16(i * 2, s)
	f.store_buffer(pcm)
	f.close()
	print("generated ", path)
