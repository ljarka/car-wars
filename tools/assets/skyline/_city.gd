## City panoramas (T-038): Warsaw (hazy far city, Palace-like tower, glass towers, panel blocks,
## tree line) and the Rooftop Helipad dusk skyline.
extends "_canvas.gd"


func _paint_warsaw() -> void:
	_far_city()
	_far_city()
	_landmarks(1150)
	_tower_cluster(3050, [[0, 44, 190], [70, 36, 150], [-80, 40, 130], [140, 30, 110]])
	_mid_blocks()
	_tree_line()
	_ground_band(GROUND)


func _block(x: int, w: int, h: int, c: Color, win: float) -> void:
	var top: int = H - h
	_rect(x, top, w, h, c)
	var wc: Color = c.darkened(win)
	for yy: int in range(top + 3, H - 2, 5):
		for xx: int in range(x + 2, x + w - 2, 4):
			_px(xx, yy, wc)
			_px(xx + 1, yy, wc)


func _far_city() -> void:
	var x: int = 0
	while x < W:
		var w: int = _rng.randi_range(30, 140)
		var h: int = _rng.randi_range(30, 135)
		_block(x, w, h, FAR.darkened(_rng.randf_range(0.0, 0.06)), 0.05)
		x += w + _rng.randi_range(-20, 40)


## Stepped tower with a spire (Palace-of-Culture-like) and a cluster of glass skyscrapers.
func _landmarks(cx: int) -> void:
	var pal: Color = FAR.darkened(0.12)
	_rect(cx - 80, H - 70, 160, 70, pal)
	_rect(cx - 55, H - 140, 110, 70, pal)
	_rect(cx - 32, H - 215, 64, 75, pal)
	_rect(cx - 18, H - 260, 36, 45, pal)
	_rect(cx - 9, H - 290, 18, 30, pal)
	_rect(cx - 2, H - 345, 4, 55, pal)
	for side: int in [-1, 1]:
		_rect(cx + side * 70 - 3, H - 100, 6, 30, pal)
		_rect(cx + side * 46 - 3, H - 165, 6, 25, pal)
	_tower_cluster(cx, [[170, 46, 250], [240, 38, 205], [-170, 40, 220], [-240, 34, 180], [320, 30, 160]])


## Tapered glass towers with banding and a mast: `[[dx, width, height], ...]` around `cx`.
func _tower_cluster(cx: int, towers: Array) -> void:
	for t: Array in towers:
		var tx: int = cx + int(t[0])
		var tw: int = int(t[1])
		var th: int = int(t[2])
		var glass: Color = GLASS.darkened(_rng.randf_range(0.0, 0.1))
		for yy: int in range(H - th, H):
			var taper: int = int(float(H - yy) / float(th) * tw * 0.18)
			for xx: int in range(tx + taper / 2, tx + tw - taper / 2):
				var band: bool = (yy % 6) == 0
				_px(xx, yy, glass.darkened(0.08) if band else glass)
		_rect(tx + tw / 2 - 1, H - th - 22, 2, 22, glass.darkened(0.15))


func _mid_blocks() -> void:
	var x: int = _rng.randi_range(0, 60)
	while x < W:
		var w: int = _rng.randi_range(70, 200)
		var h: int = _rng.randi_range(34, 78)
		_block(x, w, h, MID.darkened(_rng.randf_range(0.0, 0.08)), 0.12)
		x += w + _rng.randi_range(40, 260)


func _tree_line() -> void:
	for i: int in 900:
		var cx: int = _rng.randi_range(0, W - 1)
		var r: int = _rng.randi_range(6, 17)
		var cy: int = H - _rng.randi_range(6, 24)
		var c: Color = TREE.darkened(_rng.randf_range(-0.1, 0.15))
		for yy: int in range(cy - r, cy + r + 1):
			for xx: int in range(cx - r, cx + r + 1):
				if (xx - cx) * (xx - cx) + (yy - cy) * (yy - cy) <= r * r:
					_px(xx, yy, c)
		_rect(cx - 1, cy, 2, H - cy, c.darkened(0.2))


# --- Rooftop Helipad (dusk city seen from a roof) -----------------------------------------

func _paint_rooftop() -> void:
	var far: Color = Color(0.3, 0.22, 0.34)
	var near: Color = Color(0.17, 0.13, 0.22)
	var lit: Color = Color(1.0, 0.78, 0.48)
	for layer: int in 2:
		var c: Color = far if layer == 0 else near
		var x: int = 0
		while x < W:
			var w: int = _rng.randi_range(24, 90) if layer == 0 else _rng.randi_range(36, 120)
			var h: int = _rng.randi_range(80, 300) if layer == 0 else _rng.randi_range(60, 220)
			if _rng.randf() < 0.15:
				h += 90
			_rect(x, H - h, w, h, c.darkened(_rng.randf_range(0.0, 0.12)))
			var density: float = 0.12 if layer == 0 else 0.22
			for yy: int in range(H - h + 4, H - 2, 6 if layer == 0 else 8):
				for xx: int in range(x + 3, x + w - 3, 5 if layer == 0 else 6):
					if _rng.randf() < density:
						var wc: Color = lit.darkened(_rng.randf_range(0.0, 0.35))
						_rect(xx, yy, 2, 2 if layer == 0 else 3, wc)
			if h > 200:
				_rect(x + w / 2, H - h - 26, 2, 26, c)
				_rect(x + w / 2 - 1, H - h - 28, 4, 3, Color(1.0, 0.15, 0.1))
			x += w + _rng.randi_range(-12, 30 if layer == 0 else 70)
