## Landscape panoramas (T-038): Prairie Farm, Desert Canyon / sandbox, Scrapyard Ring.
extends "_city.gd"


# --- Prairie Farm -------------------------------------------------------------------------

func _paint_farm() -> void:
	var far: PackedFloat32Array = _profile(11, 0.016, 18.0, 80.0)
	_fill_profile(far, Color(0.58, 0.66, 0.68))
	var mid: PackedFloat32Array = _profile(23, 0.035, 8.0, 40.0)
	_fill_profile(mid, Color(0.47, 0.56, 0.38))
	for i: int in 26:
		var x: int = _rng.randi_range(0, W - 1)
		var base: int = H - int(mid[x])
		match i % 4:
			0, 1:
				_barn(x, base, _rng.randi_range(18, 30))
			2:
				_windmill(x, base, _rng.randi_range(40, 60))
			3:
				_silo_pair(x, base)
	for i: int in 700:
		var x: int = _rng.randi_range(0, W - 1)
		var cy: int = H - int(mid[x]) + _rng.randi_range(-4, 6)
		_blob(x, cy, _rng.randi_range(4, 11), TREE.lightened(_rng.randf_range(0.0, 0.18)))
	for x: int in range(30, W, 140):
		var top: int = H - int(mid[x]) - 34
		_rect(x, top, 2, 34, Color(0.32, 0.28, 0.24))
		_rect(x - 6, top + 2, 14, 2, Color(0.32, 0.28, 0.24))
		for k: int in 140:
			var sag: float = sin(float(k) / 140.0 * PI) * 6.0
			_px(x + k, top + 3 + int(sag), Color(0.25, 0.23, 0.22))
	_ground_band(Color(0.5, 0.55, 0.34))


func _barn(x: int, base: int, w: int) -> void:
	var red: Color = Color(0.62, 0.3, 0.24)
	var h: int = int(w * 0.55)
	_rect(x, base - h, w, h, red)
	for k: int in w / 2 + 2:
		_rect(x - 1 + k, base - h - k / 2, w + 2 - k * 2, 1, Color(0.42, 0.4, 0.4))
	_rect(x + w / 2 - 3, base - h / 2, 6, h / 2, red.darkened(0.35))


func _silo_pair(x: int, base: int) -> void:
	for k: int in 2:
		var sx: int = x + k * 12
		var sh: int = 44 + k * 10
		_rect(sx, base - sh, 9, sh, Color(0.74, 0.74, 0.72).darkened(k * 0.08))
		_blob(sx + 4, base - sh, 4, Color(0.66, 0.68, 0.7))


func _windmill(x: int, base: int, h: int) -> void:
	var c: Color = Color(0.36, 0.36, 0.38)
	_line(x - 5, base, x, base - h, c)
	_line(x + 5, base, x, base - h, c)
	for a: int in 8:
		var ang: float = float(a) / 8.0 * TAU
		_line(x, base - h, x + int(cos(ang) * 9.0), base - h + int(sin(ang) * 9.0), c)


# --- Desert Canyon / sandbox --------------------------------------------------------------

func _paint_desert() -> void:
	var far: PackedFloat32Array = _mesa_profile(31, 40.0, 130.0, 0.55)
	_fill_profile(far, Color(0.8, 0.64, 0.62), 9)
	var mid: PackedFloat32Array = _mesa_profile(47, 20.0, 85.0, 0.45)
	_fill_profile(mid, Color(0.74, 0.46, 0.33), 7)
	var near: PackedFloat32Array = _profile(53, 0.06, 4.0, 18.0)
	_fill_profile(near, Color(0.78, 0.58, 0.42))
	for i: int in 90:
		var x: int = _rng.randi_range(0, W - 1)
		var base: int = H - int(near[x]) + 2
		var h: int = _rng.randi_range(10, 24)
		var c: Color = Color(0.3, 0.36, 0.22)
		_rect(x, base - h, 3, h, c)
		var arm: int = _rng.randi_range(4, 8)
		_rect(x - 4, base - h / 2 - arm, 2, arm, c)
		_rect(x - 4, base - h / 2, 5, 2, c)
		_rect(x + 5, base - h / 2 - arm - 3, 2, arm, c)
		_rect(x + 3, base - h / 2 - 3, 4, 2, c)
	_ground_band(Color(0.72, 0.5, 0.36))


## Flat-topped mesas and buttes: a noise height snapped to plateaus where it is high.
func _mesa_profile(seed_off: int, lo: float, hi: float, cut: float) -> PackedFloat32Array:
	var raw: PackedFloat32Array = _profile(seed_off, 0.03, 0.0, 1.0, 3)
	var out := PackedFloat32Array()
	out.resize(W)
	for x: int in W:
		var v: float = raw[x]
		var t: float = clampf((v - cut) / 0.08, 0.0, 1.0)  # steep cliffs, flat tops
		var top: float = lerpf(lo, hi, clampf((v - cut) * 1.6 + 0.6, 0.0, 1.0))
		out[x] = lerpf(lo * 0.35, roundf(top / 6.0) * 6.0, t)
	return out


# --- Scrapyard Ring -----------------------------------------------------------------------

func _paint_scrapyard() -> void:
	var haze: Color = Color(0.66, 0.6, 0.54)
	var x: int = 0
	while x < W:
		var w: int = _rng.randi_range(40, 160)
		_block(x, w, _rng.randi_range(18, 60), haze.darkened(_rng.randf_range(0.0, 0.06)), 0.04)
		x += w + _rng.randi_range(-10, 60)
	var ind: Color = Color(0.48, 0.44, 0.4)
	for i: int in 9:
		_cooling_tower(_rng.randi_range(0, W - 1), _rng.randi_range(70, 100), haze.darkened(0.12))
	for i: int in 22:
		var sx: int = _rng.randi_range(0, W - 1)
		var sh: int = _rng.randi_range(90, 170)
		_rect(sx, H - sh, 7, sh, ind.darkened(_rng.randf_range(0.0, 0.1)))
		for b: int in 3:
			_rect(sx, H - sh + 6 + b * 10, 7, 4, Color(0.72, 0.3, 0.24) if b % 2 == 0 else Color(0.86, 0.84, 0.8))
		for p: int in 9:
			_soft_blob(sx + 4 + p * 9 + _rng.randi_range(-3, 3), H - sh - 6 - p * 6, 8 + p * 2, Color(0.62, 0.6, 0.58, 0.45 - p * 0.04))
	for i: int in 12:
		_crane(_rng.randi_range(0, W - 1), _rng.randi_range(80, 130), ind.darkened(0.15))
	for i: int in 14:
		var gx: int = _rng.randi_range(0, W - 1)
		var gw: int = _rng.randi_range(40, 70)
		_rect(gx, H - 40, gw, 40, ind.lightened(0.05))
		for k: int in gw:
			var d: float = (float(k) / float(gw) - 0.5) * 2.0
			_rect(gx + k, H - 40 - int((1.0 - d * d) * 8.0), 1, int((1.0 - d * d) * 8.0), ind.lightened(0.05))
	x = 0
	while x < W:
		var w: int = _rng.randi_range(80, 220)
		var h: int = _rng.randi_range(22, 40)
		_rect(x, H - h, w, h, ind.darkened(0.1))
		for k: int in range(0, w, 16):
			for j: int in 8:
				_rect(x + k + j, H - h - j, 1, j, ind.darkened(0.1))
		x += w + _rng.randi_range(60, 300)
	_ground_band(Color(0.52, 0.42, 0.34))


func _cooling_tower(cx: int, h: int, c: Color) -> void:
	for yy: int in h:
		var t: float = float(yy) / float(h)
		var half: int = int(lerpf(34.0, 22.0, sin(t * PI * 0.75)) + t * 4.0)
		_rect(cx - half, H - 1 - yy, half * 2, 1, c)


func _crane(x: int, h: int, c: Color) -> void:
	_rect(x, H - h, 4, h, c)
	for yy: int in range(H - h, H, 8):
		_line(x, yy, x + 4, yy + 8, c)
	_rect(x - 30, H - h, 110, 3, c)
	_line(x + 2, H - h - 14, x - 30, H - h, c)
	_line(x + 2, H - h - 14, x + 80, H - h, c)
	_rect(x + 50, H - h + 3, 1, 30, c)

