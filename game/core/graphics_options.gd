## Graphics options (T-068, Settings -> Graphics): what each quality preset means, the player's own
## changes on top of it, and applying the result. `values` = {scale, shadows, glow, effects, smooth}.
## Public (static): `PRESETS`, `SCALES`, `SWITCHES`, `base_scale()`, `resolve(preset, overrides)`,
## `sanitize(raw)`, `values_equal(key, a, b)`, `next_scale(now)`,
## `apply(values, tuning, root, set_flags, flag_setter)`.
class_name GraphicsOptions
extends RefCounted

## Without `scale` a preset draws at the platform's own scale (`base_scale`). `effects` = full
## particle counts; `smooth` = 4x MSAA, off in every preset until its cost is measured on a phone.
const PRESETS: Dictionary = {
	"auto": {"shadows": true, "glow": true, "effects": true, "smooth": false},
	"high": {"shadows": true, "glow": true, "effects": true, "smooth": false, "phone_scale": 0.9},
	"low": {"shadows": false, "glow": false, "effects": false, "smooth": false, "phone_scale": 0.5},
}
const SCALES: Array[float] = [0.5, 0.6, 0.75, 0.9, 1.0]
const SWITCHES: Array[String] = ["shadows", "glow", "effects", "smooth"]


## 0.6 on Android (T-042: 0.75 -> 0.6 took Warsaw from ~40 to 54-59 FPS), 0.8 on iOS, 1.0 on desktop.
static func base_scale() -> float:
	return float(ProjectSettings.get_setting_with_override("rendering/scaling_3d/scale"))


static func resolve(preset: String, overrides: Dictionary) -> Dictionary:
	var out: Dictionary = (PRESETS.get(preset, PRESETS["auto"]) as Dictionary).duplicate()
	var phone: bool = OS.has_feature("android") or OS.has_feature("ios")
	out["scale"] = float(out["phone_scale"]) if phone and out.has("phone_scale") else base_scale()
	out.erase("phone_scale")
	out.merge(overrides, true)
	return out


## Keeps only known options with sane values (a profile file can be old or edited).
static func sanitize(raw: Variant) -> Dictionary:
	var out: Dictionary = {}
	if not raw is Dictionary:
		return out
	var d: Dictionary = raw
	for key: String in SWITCHES:
		if d.get(key) is bool:
			out[key] = d[key]
	if d.get("scale") is float or d.get("scale") is int:
		out["scale"] = clampf(float(d["scale"]), SCALES[0], 1.0)
	return out


static func values_equal(key: String, a: Variant, b: Variant) -> bool:
	if key == "scale":
		return is_equal_approx(float(a), float(b))
	return bool(a) == bool(b)


static func next_scale(now: float) -> float:
	for s: float in SCALES:
		if s > now + 0.001:
			return s
	return SCALES[0]


static func apply(values: Dictionary, tuning: TuningConfig, root: Viewport, set_flags: bool,
		flag_setter: Callable = Callable()) -> void:
	if set_flags and (tuning != null or flag_setter.is_valid()):
		var flags: Dictionary = {
			"vfx.low_quality": not bool(values["effects"]),
			"vfx.sun_shadows": bool(values["shadows"]),
			"vfx.glow": bool(values["glow"]),
		}
		for key: String in flags:
			if flag_setter.is_valid():
				flag_setter.call(key, flags[key])
			elif tuning != null:
				tuning.set_value(key, flags[key])
	if root != null:
		root.scaling_3d_scale = float(values["scale"])
		root.msaa_3d = Viewport.MSAA_4X if bool(values["smooth"]) else Viewport.MSAA_DISABLED
