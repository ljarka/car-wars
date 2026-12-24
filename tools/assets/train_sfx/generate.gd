## Deterministic train sounds for Frost Pass (T-058, CC0 1.0), pure synthesis, 16-bit mono WAV.
## Run through `./scripts/build-assets.sh train_sfx`:
##   crossing_bell.wav  (loop, two strikes), train_whistle.wav (steam chord), train_chug.wav (loop,
##   four exhaust beats over a rumble).
extends SceneTree

const RATE: int = 32000

var _rng := RandomNumberGenerator.new()


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("usage: -- <out_dir>")
		quit(2)
		return
	_rng.seed = 58
	_save(_bell(), args[0], "crossing_bell.wav", 0.7)
	_save(_whistle(), args[0], "train_whistle.wav", 0.8)
	_save(_chug(), args[0], "train_chug.wav", 0.9)
	quit(0)


## Two strikes per second; partials of a small cast bell. Tails wrap round, so the loop is seamless.
func _bell() -> PackedFloat32Array:
	var out: PackedFloat32Array = _silence(1.0)
	var partials: Array = [[880.0, 1.0, 5.0], [1765.0, 0.6, 7.0], [2140.0, 0.45, 9.0], [2965.0, 0.3, 13.0], [4410.0, 0.15, 22.0]]
	for strike: int in 2:
		var start: int = strike * RATE / 2
		for i: int in RATE:
			var t: float = float(i) / RATE
			var v: float = 0.0
			for p: Array in partials:
				v += sin(TAU * float(p[0]) * t) * float(p[1]) * exp(-t * float(p[2]))
			out[(start + i) % out.size()] += v * minf(t * 900.0, 1.0)
	return out


func _whistle() -> PackedFloat32Array:
	var length: float = 2.1
	var out: PackedFloat32Array = _silence(length)
	var notes: PackedFloat32Array = [311.1, 370.0, 440.0, 523.3, 622.3]
	var phase: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0, 0.0]
	var breath: float = 0.0
	for i: int in out.size():
		var t: float = float(i) / RATE
		var env: float = smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(length - 0.45, length, t))
		var bend: float = 1.0 - 0.05 * exp(-t * 14.0) - 0.05 * smoothstep(length - 0.5, length, t)
		var v: float = 0.0
		for k: int in notes.size():
			phase[k] += TAU * notes[k] * bend * (1.0 + 0.003 * sin(TAU * (5.0 + k * 0.4) * t)) / RATE
			v += sin(phase[k]) + 0.35 * sin(phase[k] * 2.0) + 0.12 * sin(phase[k] * 3.0)
		breath = lerpf(breath, _rng.randf_range(-1.0, 1.0), 0.45)
		out[i] = (v + breath * 1.6) * env
	return out


## 0.8 s = four beats, the first one accented.
func _chug() -> PackedFloat32Array:
	var out: PackedFloat32Array = _silence(0.8)
	var beat: int = out.size() / 4
	for b: int in 4:
		var low: float = 0.0
		var mid: float = 0.0
		for i: int in beat * 2:
			var t: float = float(i) / RATE
			var noise: float = _rng.randf_range(-1.0, 1.0)
			mid = lerpf(mid, noise, 0.22)
			low = lerpf(low, mid, 0.09)
			var env: float = smoothstep(0.0, 0.015, t) * exp(-t * 13.0) * (1.25 if b == 0 else 1.0)
			out[(b * beat + i) % out.size()] += (mid * 0.7 + low * 3.2) * env
	for i: int in out.size():
		var t: float = float(i) / RATE
		out[i] += 0.10 * sin(TAU * 45.0 * t) + 0.06 * sin(TAU * 70.0 * t)
	return out


func _silence(seconds: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(seconds * RATE))
	return out


func _save(samples: PackedFloat32Array, dir: String, file: String, peak: float) -> void:
	var top: float = 0.0001
	for v: float in samples:
		top = maxf(top, absf(v))
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i: int in samples.size():
		data.encode_s16(i * 2, int(samples[i] / top * peak * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	var path: String = dir.path_join(file)
	if wav.save_to_wav(path) != OK:
		push_error("cannot write " + path)
	print("generated ", path)
